class_name MapEditTest
extends Node
## Checks for the map editor and map packs. test_driver.gd starts these: -- --mapedit   pictures (needs a window): -- --mapeditpics=FOLDER
var main
var bot: TestDriver
var fails := 0
var ed: MapEditor
func ok(nm: String, good: bool, note := "") -> void: fails += int(not good); print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
func wait(n: int) -> void: for k in n: await get_tree().physics_frame
func frames(n: int) -> void: for k in n: await get_tree().process_frame
func ground(x: float, z: float) -> Vector3: return Vector3(x, main.packs.top(x, z) if main.packs.awake else main.world.height(x, z), z)
## Point the middle of the screen at a place.
func aim_at(p: Vector3, back := Vector3(0, 11, 12)) -> void: ed.look_from(p + back, p); await frames(2)
func pad_key(b: JoyButton, down := true) -> void: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; e.pressure = float(down); Input.parse_input_event(e); await frames(2)
func tap(b: JoyButton) -> void: await pad_key(b, true); await pad_key(b, false)
func key(k: Key, ctrl := false, shift := false) -> void:
	for down in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; e.ctrl_pressed = ctrl; e.shift_pressed = shift; Input.parse_input_event(e); await frames(2)
## Click in the middle of the screen. Without a window that screen is tiny and square.
func click(shift := false) -> void:
	var at := get_viewport().get_screen_transform() * (ed.ui.size * 0.5)
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; m.relative = Vector2(8, 0); Input.parse_input_event(m); await frames(2)
	for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; e.global_position = at; e.shift_pressed = shift; Input.parse_input_event(e); await frames(3)
## The whole map as one number: ground, mud, ribbons, trees, grass, rocks, logs, tires, water, trails.
func print_of(parts := false) -> Variant:
	var w: World = main.world; var o: Obstacles = main.obstacles; var out := {"ground": hash(w.h), "mud": hash(w.mud.bytes), "mudblocks": hash(w.mud.blocks.keys().map(func(k): return str(k)).reduce(func(a, b): return a + hash(b), 0)), "paths": hash(w.paths.get_data()), "trees": hash(w.trees), "grass": hash(w.grass), "side": hash(str(main.side.list.map(func(a): return [a.name, a.pts]))), "fixed": hash(str(o.fixed_nodes.map(func(b): return b.position))), "tires": hash(_sorted(o.tires.tires.map(func(t): return str(t.at)))), "loose": hash(str(o.data.loose)), "pools": hash(str(w.river.pools)), "logs": hash(str(o.logs.values().filter(func(l): return not l.ours).map(func(l): return [l.id, l.type, l.home])))}
	var rocks := 0
	for c in o.rock_cells: for r in o.rock_cells[c]: rocks = hash([rocks, r[1], r[2], r[3]])
	out.seen = hash([o.fixed_nodes.map(func(b): return [b.visible, b.collision_layer]), _sorted(o.tires.tires.map(func(t): return str([t.at.origin, t.node.visible, t.solid.map(func(q): return q.collision_layer)]))), o.data.spots, o.get_children().filter(func(n): return n is Node3D and not n is DownedLog).map(func(n): return n.visible)])
	out.rocks = rocks; var solid := (w.ground_solid.shape as HeightMapShape3D).map_data; out.solid = hash(solid); return out if parts else hash(out)
static func _sorted(a: Array) -> Array: a.sort(); return a
static func differ(a: Dictionary, b: Dictionary) -> String:
	var out := []
	for k in a: if a[k] != b[k]: out.append(k)
	return ", ".join(out)
## What a pack holds, for comparing.
static func words(p: Dictionary) -> String: return MapPacks.hash_of(p)
func edit(p: Dictionary) -> void: ed = MapEditor.open(main, p); main.using_pad = true; ed.ui._step = -1; ed.ui._guide_look(); await frames(4)

func run() -> void:
	await wait(5); main.jobs.quiet = true
	if bot.arg("only") == "example": await example(); get_tree().quit(); return
	if bot.arg("only") == "sink": await sink(); get_tree().quit(); return
	if bot.arg("only") == "poses": await poses(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	if bot.arg("only") == "typed": await typed(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	if bot.arg("only") == "gone": await gone(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	if bot.arg("only") == "together": await together(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	if bot.arg("only") == "build": await build(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	if bot.arg("only") == "kinds": await kinds(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	if bot.arg("only") == "big": await big(); print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0)); return
	var start: Dictionary = print_of(true); var W: World = main.world; var money: int = main.save.money
	ok("no packs, nothing changed", MapPacks.on().is_empty() and not main.packs.awake)
	main.menu.show_maps(); await frames(3); ok("the page opens with the packs that came with the game", main.menu.page == "maps", "%d packs" % MapPacks.list().size())
	for l in MapPacks.list(): ok("pack \"%s\" can be used" % l.name, l.wrong == "", l.wrong)
	main.menu.back(); ok("and Back goes to Tools, then to the title", main.menu.page == "tools"); main.menu.back(); ok("the title", main.menu.page == "title")
	# ---- one of everything
	await edit(MapPacks.fresh("Test pack")); ok("a new pack opens", main.state == "edit" and ed.tool == "rock" and not ed.dirty()); var spot := Vector3(60, 0, 40)
	for q in 40:      # somewhere open and dry
		var p := Vector3(60 + (q % 8) * 26, 0, 40 + (q / 8) * 26)
		if W.water_depth(ground(p.x, p.z)) == 0.0 and W.normal(p.x, p.z).y > 0.985 and not main.side.under(ground(p.x, p.z)).size() and W.mud.thick(p.x, p.z) == 0.0: spot = p; break
	spot = ground(spot.x, spot.z); var L := ed.layer
	var i := 0
	for nm in MapPacks.shapes(): ed.opt.shape = nm; ed.opt.size = 0.5 + i * 0.1; await aim_at(ground(spot.x - 14 + i * 2.6, spot.z - 10)); await tap(JOY_BUTTON_A); i += 1
	ok("every rock shape goes down with the controller", ed.used("rock") == MapPacks.shapes().size(), "%d" % ed.used("rock"))
	var hit := false; var r0: Dictionary = L.things.values()[0]; var at := L.place_of(r0).origin; await wait(2); var ray: Dictionary = W.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6, at + Vector3.DOWN * 2, 1)); hit = ray and ray.collider.has_meta("kind") and ray.collider.get_meta("kind") == "rock"
	ok("a rock is solid right away", hit)
	ed.use("log"); await aim_at(ground(spot.x - 8, spot.z - 4)); await tap(JOY_BUTTON_A); ed.opt.fixed = false; ed.opt.log = "small"; await aim_at(ground(spot.x, spot.z - 4)); await tap(JOY_BUTTON_A)
	ed.use("tire"); await aim_at(ground(spot.x + 6, spot.z - 4)); await tap(JOY_BUTTON_A); ed.opt.flat = false; await aim_at(ground(spot.x + 8.5, spot.z - 4)); await tap(JOY_BUTTON_A); ed.opt.soft = false; ed.opt.flat = true; await aim_at(ground(spot.x + 11, spot.z - 4)); await tap(JOY_BUTTON_A)
	ed.use("sign"); ed.opt.planked = false; ed.opt.text = "Hello there"; await aim_at(ground(spot.x - 12, spot.z)); await tap(JOY_BUTTON_A)
	ok("fixed and loose logs, soft and loose tires, a sign", ed.used("log") == 1 and ed.used("loose") == 2 and ed.used("tire") == 2 and ed.used("sign") == 1, "%d %d %d %d" % [ed.used("log"), ed.used("loose"), ed.used("tire"), ed.used("sign")])
	ok("loose ones are real logs of the game", main.obstacles.data.loose.size() == L._loose0.size() + 2 and main.obstacles.logs.has(Obstacles.LOOSE + L._loose0.size() + 1))
	ed.use("stamp"); ed.opt.many = 0.7; await aim_at(ground(spot.x - 8, spot.z + 9)); await tap(JOY_BUTTON_A); var n1 := ed.used("rock"); ed.opt.stamp = "tires"; await aim_at(ground(spot.x + 6, spot.z + 9)); await tap(JOY_BUTTON_A)
	ok("stamps put down many at once", n1 > MapPacks.shapes().size() + 15 and ed.used("tire") > 8, "%d rocks, %d tires" % [n1 - MapPacks.shapes().size(), ed.used("tire") - 2])
	var tree := -1
	for t in range(0, W.trees.size(), 5): if Vector2(W.trees[t] - spot.x, W.trees[t + 2] - spot.z).length() > 45.0 and Vector2(W.trees[t] - spot.x, W.trees[t + 2] - spot.z).length() < 90.0: tree = t; break
	ed.opt.stamp = "clear"; ed.opt.stamp_size = 4.0; await aim_at(ground(W.trees[tree], W.trees[tree + 2])); await tap(JOY_BUTTON_A); await frames(6); ok("trees can be taken away", W.trees[tree] > 5000.0 and L.bare.size() == 1); ed.trees(); ed.trees()
	# ---- brushes
	var hill := ground(spot.x + 34, spot.z); var h1: float = hill.y; ed.use("ground"); ed.opt.ground = "up"; ed.opt.power = 1.0; await aim_at(hill, Vector3(0, 30, 20)); await pad_key(JOY_BUTTON_A); await frames(50); await pad_key(JOY_BUTTON_A, false); await wait(3)
	var h2: float = W.height(hill.x, hill.z); ray = W.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(hill.x, 400, hill.z), Vector3(hill.x, -10, hill.z), 1))
	ok("a hill grows, and it is solid", h2 > h1 + 2.0 and ray and absf(ray.position.y - h2) < 0.06, "%.2f to %.2f m, solid at %.2f" % [h1, h2, ray.position.y if ray else -1.0])
	ed.opt.ground = "smooth"; await pad_key(JOY_BUTTON_A); await frames(30); await pad_key(JOY_BUTTON_A, false); var h3 := W.height(hill.x, hill.z); ed.opt.ground = "down"; await aim_at(ground(hill.x, hill.z + 30), Vector3(0, 30, 20)); await pad_key(JOY_BUTTON_A); await frames(20); await pad_key(JOY_BUTTON_A, false); ed.opt.ground = "flat"; await pad_key(JOY_BUTTON_A); await frames(20); await pad_key(JOY_BUTTON_A, false)
	ok("smooth, lower and flatten work", h3 < h2 - 0.05 and W.height(hill.x, hill.z + 30) != L.h0[0]); ed.use("ground"); ed.opt.ground = "up"; ed.opt.ground_size = 20.0; var c: Array = W.data.camp; var ch := W.height(c[0], c[2]); await aim_at(ground(c[0], c[2]), Vector3(0, 30, 20)); await pad_key(JOY_BUTTON_A); await frames(15); await pad_key(JOY_BUTTON_A, false); ok("camp cannot be changed", W.height(c[0], c[2]) == ch)
	ed.use("mud"); var bog := ground(spot.x - 34, spot.z); await aim_at(bog, Vector3(0, 20, 14)); await pad_key(JOY_BUTTON_A); await frames(20); await pad_key(JOY_BUTTON_A, false)
	ok("mud is painted: deep, drawn, and level with the ground", W.mud.thick(bog.x, bog.z) > 0.25 and W.mud.blocks.has(Vector2i(floori((bog.x + World.HALF) / 16.0), floori((bog.z + World.HALF) / 16.0))) and absf(L.top(bog.x, bog.z) - bog.y) < 0.06, "%.2f m" % W.mud.thick(bog.x, bog.z))
	await mud_colours(bog)
	ed.use("water"); var pond := ground(spot.x, spot.z + 34); await aim_at(pond, Vector3(0, 20, 14)); await pad_key(JOY_BUTTON_A); await frames(20); await pad_key(JOY_BUTTON_A, false); var deep := W.water_depth(ground(pond.x, pond.z))
	ok("a pond is dug and full", deep > 0.5 and deep < 0.8 and L.water.size() > 12, "%.2f m deep, %d squares" % [deep, L.water.size()]); var spill := 0
	for k in L.water: for q in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if not L.water.has(k + q): var x: float = (k.x + q.x + 0.5) * 2.0 - World.HALF; var z: float = (k.y + q.y + 0.5) * 2.0 - World.HALF; spill += int(L.top(x, z) < L.water[k] - 0.1); if L.top(x, z) < L.water[k] - 0.1 and spill < 4: print("      spill ", k, " ", q, " ", L.top(x, z), " ", L.water[k], " from the middle ", Vector2(x - pond.x, z - pond.z))
	ok("no water stands beside lower ground", spill == 0, "%d" % spill)
	# ---- a trail
	ed.use("trail"); var way := []
	for q in 6: way.append(ground(spot.x - 40 + q * 17.0, spot.z + 60 + sin(q * 1.3) * 9.0))
	for p in way: await aim_at(p, Vector3(0, 24, 18)); await tap(JOY_BUTTON_A)
	var nm: String = L.trails[ed.trail].name if ed.trail != 0 else ""; var si: int = main.side.find(nm); ok("clicked points become a side trail", ed.used("trail") == 1 and L.trails.values()[0].pts.size() == 6 and si >= 52, "%s, %d m" % [nm, main.side.length(si) if si >= 0 else 0.0]); var mid: Vector3 = main.side.point(si, 20); ok("with a ribbon on the ground and no tree in the way", W.path_at(mid) > 0.7 and not range(0, W.trees.size(), 5).any(func(t): return Vector2(W.trees[t] - mid.x, W.trees[t + 2] - mid.z).length() < 1.6), "%.2f" % W.path_at(mid))
	var bump := func() -> float:
		var worst := 0.0
		for q in range(3, main.side.list[si].pts.size() - 3): var p: Vector3 = main.side.point(si, q); var d: Vector3 = main.side.point(si, q + 1) - p; var s := Vector3(-d.z, 0, d.x).normalized() * 1.5; worst = maxf(worst, absf(L.top(p.x + s.x, p.z + s.z) - L.top(p.x - s.x, p.z - s.z)))
		return worst
	var b0: float = bump.call(); ed.brush.level_trail(ed.trail); var b1: float = bump.call(); ok("levelling makes it flat from side to side", b1 < maxf(b0 * 0.6, 0.12), "%.2f to %.2f m" % [b0, b1])
	await aim_at(way[2], Vector3(0, 24, 18)); await pad_key(JOY_BUTTON_A); var to := ground(way[2].x + 3, way[2].z + 6); ed.look_from(to + Vector3(0, 24, 18), to); await frames(3); await pad_key(JOY_BUTTON_A, false); ok("a point can be dragged", absf(L.trails[ed.trail].pts[2][1] - way[2].z - 6.0) < 1.0, "%.1f" % (L.trails[ed.trail].pts[2][1] - way[2].z))
	# ---- choose, move, turn, copy, delete, with keys and mouse
	main.using_pad = false; await key(KEY_1); ed.sel = []; var rk: int = L.things.keys()[2]; at = L.place_of(L.things[rk]).origin; ed.look_from(at + Vector3(0, 9, 5), at); await click(); ok("a click chooses the rock under the mouse", ed.sel == [rk], "%s at %s" % [ed.sel, ed.pointer()]); ed.sel = [rk]; var was: Array = L.things[rk].q.duplicate()
	await key(KEY_Q); ok("Q turns it", L.things[rk].q != was); await key(KEY_R); await key(KEY_EQUAL); var steps := ed.undo.size(); await key(KEY_D, true); ok("Ctrl+D copies", ed.sel.size() == 1 and ed.sel[0] != rk and ed.undo.size() == steps + 1); var copy_: int = ed.sel[0]; await key(KEY_DELETE); ok("Delete deletes", not L.things.has(copy_)); await key(KEY_A, true); ok("Ctrl+A chooses all", ed.sel.size() == L.things.size()); var h := words(L.pack(ed.info)); await key(KEY_E); await key(KEY_Z, true); ok("undo of turning everything", words(L.pack(ed.info)) == h); ed.cancel()
	# ---- undo and redo everything
	main.using_pad = true; await frames(12); L.finish(); ed.redo.clear(); var full: Dictionary = print_of(true); h = words(L.pack(ed.info)); var n := ed.undo.size()
	while ed.undo.size() > 0: ed.step(true)
	L.finish(); var none := L.pack(ed.info); ok("undo goes back to the empty pack", none.things.is_empty() and none.trails.is_empty() and none.water.is_empty() and none.ground.is_empty() and none.mud.is_empty(), "%d steps" % n); var d := differ(start, print_of(true)); ok("and the map is as it came", d in ["", "logs"], d)
	while ed.redo.size() > 0: ed.step(false)
	L.finish(); d = differ(full, print_of(true));  ok("redo brings all of it back", words(L.pack(ed.info)) == h and d == "", d)
	# ---- test drive
	var eye0 := ed.eye; await aim_at(spot); eye0 = ed.eye; var cash: int = main.save.money; main.save.money += 77; main.using_pad = false; await key(KEY_P); ok("test drive: the truck is there", ed.testing and main.state == "play" and main.truck.visible and Vector2(main.truck.global_position.x - spot.x, main.truck.global_position.z - spot.z).length() < 3.0); await wait(200); bot.active = true; main.truck.handbrake = false; main.truck.throttle = 0.7; await wait(240); bot.active = false
	var gone := Vector2(main.truck.global_position.x - spot.x, main.truck.global_position.z - spot.z).length(); ok("it stands and drives", gone > 2.0 and main.truck.global_position.y > W.height(main.truck.global_position.x, main.truck.global_position.z) - 0.5, "%.1f m" % gone); await key(KEY_ESCAPE); ok("Esc goes back to the same place", not ed.testing and main.state == "edit" and ed.eye.distance_to(eye0) < 0.5 and not main.truck.visible and ed.ui.visible)
	main.using_pad = true; await tap(JOY_BUTTON_START); ok("Start opens the menu", ed.ui.page == "menu"); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A); ok("and Save in it works with the controller", not ed.dirty() and ed.ui.page == "menu"); await tap(JOY_BUTTON_B); MapPacks.erase(ed.info.id); ed.saved_at = -1; ed.drive(); await wait(30); await tap(JOY_BUTTON_START); ok("the controller comes back too", not ed.testing and ed.ui.page == "")
	ed.use("mud"); ed.drive(); var plain: bool = not W.mud.depth_view; ed.stop_drive(); ok("no mud colours in a test drive, and they are back after", plain and W.mud.depth_view); ed.use("pick")
	# ---- controller: every tool, every row
	for q in MapEditor.TOOLS.size(): await tap(JOY_BUTTON_RIGHT_SHOULDER); for k in maxi(ed.ui.rows.size(), 1): await tap(JOY_BUTTON_DPAD_RIGHT); await tap(JOY_BUTTON_DPAD_DOWN)
	ok("all tools and settings can be reached with the controller", true, "at %s" % ed.tool); await tap(JOY_BUTTON_Y); await tap(JOY_BUTTON_LEFT_STICK)
	# ---- the checker
	var list := MapCheck.look(ed); print("      checker: ", list.map(func(a): return a.text)); ok("the checker speaks up", list.size() > 0); while ed.redo.size() > 0: ed.step(false)
	var bad_t := {"name": "Wall", "stars": 1.0, "width": 3.0, "pts": []}; var steep := Vector3.ZERO; var best := 0.0
	for q in 4000: var p := Vector3(-900 + (q % 63) * 28.0, 0, -900 + (q / 63) * 28.0); var s := absf(W.height(p.x + 14, p.z) - W.height(p.x - 14, p.z)); if s > best: best = s; steep = p
	bad_t.pts = [[steep.x - 14, steep.z], [steep.x + 14, steep.z]]; var tk := ed.number(); ed.change_trail("test", tk, bad_t); list = MapCheck.look(ed); ok("it finds a trail that is too steep", list.any(func(a): return a.bad and "Wall is too steep" in a.text), "%.0f m over 28" % best); ed.step(true)
	bad_t.pts = [[40.0, 95.0], [70.0, 95.0]]; bad_t.name = "Wet"; ed.change_trail("test", tk, bad_t); ok("and one that starts in the lake", MapCheck.look(ed).any(func(a): return "in water" in a.text or "deep" in a.text)); ed.step(true); ed.redo.clear()
	# ---- save, leave, play with it
	ed.info.name = "Test pack"; ed.info.about = "Made by a test"; full = print_of(true); h = words(L.pack(ed.info)); var id: String = ed.info.id; ed.autosave(); ed._auto_wait(); ok("a safety copy is kept", MapPacks.read(MapPacks.AUTO + "/" + id).wrong == ""); ok("saving works", ed.save() == "" and not ed.dirty() and not DirAccess.dir_exists_absolute(MapPacks.AUTO + "/" + id)); var got := MapPacks.read(MapPacks.OWN + "/" + id); ok("what is on the disk is what was built", got.wrong == "" and words(got.pack) == h, got.wrong)
	ed.use("mud"); ed.leave(); await wait(5); ok("no mud colours are left in the game", not W.mud.depth_view and shown() == 0 and W.tree_mat.get_shader_parameter("ghost") == 0.0 and W.grass_nodes.values().all(func(l): return l.all(func(n): return n.visible))); ok("leaving gives the save, the truck and the title back", main.state == "title" and main.save.money == cash and main.truck.visible and not main.truck.freeze and main.editor == null, "$%d" % main.save.money); d = differ(start, print_of(true)); ok("pack off: the map is exactly as it came", d in ["", "logs"], d)
	MapPacks.set_on(id, true); var t0 := Time.get_ticks_msec(); main.packs.play(); print("      switching it on took %d ms" % (Time.get_ticks_msec() - t0)); d = differ(full, print_of(true)); ok("pack on: the same world as in the editor", d in ["", "solid", "solid, logs", "logs, solid", "logs"], d); ok("and the solid ground fits", (W.ground_solid.shape as HeightMapShape3D).map_data == main.packs.hs)
	si = main.side.find(nm); main.menu._go(); bot.active = true; var a: Vector3 = main.side.point(si, 1); main.save.sides = {}; main.save.money = 0
	for q in range(0, main.side.list[si].pts.size(), 3): var p: Vector3 = main.side.point(si, q); var e: Vector3 = main.side.point(si, q + 1) - main.side.point(si, q - 1); main.truck.place(p + Vector3.UP * 0.9, atan2(-e.x, -e.z)); await wait(14)
	await wait(20); ok("its trail pays like a side trail", main.side.done(si) == 1 and int(main.save.money) > 50, "$%d" % int(main.save.money)); main.save.board = [{"type": "side", "dest": nm}]; bot.active = false; main.store()
	# ---- the pack goes away: the save must live on
	main.menu.show_title(); MapPacks.set_on(id, false); main.packs.play(); main._load(); main.jobs.load_board(); main.menu.log_page = 4; main.menu.show_log(); await wait(10); main.menu.show_title(); ok("a save with a trail from a pack that is gone still loads", main.side.find(nm) < 0 and main.save.sides.has(nm) and main.save.sides[nm] == 1 and main.side.count() == 0); d = differ(start, print_of(true)); ok("and the map is the old one", d in ["", "logs"], d)
	await sharing(id, h); await hostile(id); await two(id); await together(); await poses(); await typed(); await gone(); await build(); await big()
	print("MAPEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0))

func sharing(id: String, h: String) -> void:
	var z := MapPacks.export_zip(id); ok("export makes one .zip", z[1] == "" and FileAccess.file_exists(z[0]), "%s %d bytes" % [z[0], FileAccess.get_file_as_bytes(z[0]).size()]); MapPacks.set_on(id, true); var mine := MapPacks.list_hash(); ok("the same packs: nothing to say", MapPacks.missing(mine) == ""); MapPacks.set_on(id, false); var s := MapPacks.missing(mine); ok("a pack that is off is named", "Test pack" in s and "switched on" in s, s); MapPacks.erase(id); ok("a pack can be deleted", MapPacks.dir_of(id) == ""); s = MapPacks.missing(mine); ok("a missing pack is named", s == "You need the map pack \"Test pack\".", s)
	var got := MapPacks.import(z[0]); ok("import brings it back whole", got.wrong == "" and got.id == id and words(MapPacks.read(MapPacks.dir_of(id)).pack) == h, got.wrong); MapPacks.set_on(id, true); ok("and it counts as the same pack", MapPacks.missing(mine) == ""); var other := [[id, "Test pack", "0123456789abcdef"]]; s = MapPacks.missing(other); ok("another version is noticed", "another version" in s, s); s = MapPacks.missing([]); ok("one pack too many is noticed", "Switch off" in s, s)
	s = MapPacks.missing(mine, []); ok("a host can say it for the one who joins", s == "You need the map pack \"Test pack\".", s)
	s = MapPacks.missing(range(8).map(func(q): return ["pack_%d" % q, "A rather long name for a pack", "x"])); ok("the line stays short", s.length() <= 120 and "more" in s, s)
	for x in ["text", [1, 2], [[1, 2, 3]], [["../x", "a", "b"]], range(99)]: s = MapPacks.missing(x); ok("a broken list from the network is refused", "Could not read" in s, str(x).left(30))
	MapPacks.set_on(id, false); var p: Dictionary = MapPacks.read(MapPacks.dir_of(id)).pack; p.about = "x"; p.things.pop_back(); var other_dir := "user://elsewhere"; MapPacks.write(p, other_dir); got = MapPacks.import(other_dir + "/" + id); ok("a folder with another version asks first", got.have and got.wrong == ""); got = MapPacks.import(other_dir + "/" + id, true); ok("and then takes its place", not got.have and MapPacks.read(MapPacks.dir_of(id)).pack.things.size() == p.things.size())
## Packs that are broken or mean must be refused with a reason, and never crash.
func hostile(id: String) -> void:
	var good := MapPacks.to_files(MapPacks.read(MapPacks.dir_of(id)).pack); var no := func(nm: String, change: Callable) -> void:
		var f := good.duplicate(); var j = JSON.parse_string(f["things.json"].get_string_from_utf8()); var i = JSON.parse_string(f["pack.json"].get_string_from_utf8()); change.call(f, j, i)
		if f.has("things.json") and f["things.json"] == good["things.json"]: f["things.json"] = JSON.stringify(j).to_utf8_buffer()
		if f.has("pack.json") and f["pack.json"] == good["pack.json"]: f["pack.json"] = JSON.stringify(i).to_utf8_buffer()
		var got := MapPacks.parse(f); ok("refused: " + nm, got.wrong != "", got.wrong)
	no.call("no things.json", func(f, _j, _i): f.erase("things.json")); no.call("half a file", func(f, _j, _i): f["things.json"] = good["things.json"].slice(0, 300)); no.call("not JSON", func(f, _j, _i): f["pack.json"] = "extends Node".to_utf8_buffer()); no.call("a list instead", func(f, _j, _i): f["things.json"] = "[1,2]".to_utf8_buffer()); no.call("a newer format", func(_f, _j, i): i.format = 99.0); no.call("an id that is a path", func(_f, _j, i): i.id = "../../evil"); no.call("no name", func(_f, _j, i): i.name = "\n\t  ")
	no.call("a kind that is not there", func(_f, j, _i): j.things[0].k = "script"); no.call("a rock shape that is not there", func(_f, j, _i): j.things[0].t = "res://evil.tscn"); no.call("a place outside the map", func(_f, j, _i): j.things[0].at = [5000.0, 0.0, 0.0]); no.call("numbers that are text", func(_f, j, _i): j.things[0].at = ["a", 0, 0]); no.call("a turn that cannot be", func(_f, j, _i): j.things[0].q = [0.0, 0.0, 0.0, 0.0]); no.call("a giant rock", func(_f, j, _i): j.things[0].s = [900.0, 1.0, 1.0]); no.call("too many things", func(_f, j, _i): for q in 3000: j.things.append(j.things[0])); no.call("too many signs", func(_f, j, _i): for q in 60: j.things.append({"k": "sign", "text": "x", "at": [0, 0, 0], "q": [0, 0, 0, 1]})); no.call("numbers that are not finite", func(f, _j, _i): f["things.json"] = '{"things":[{"k":"sign","text":"x","at":[1e999,0,0],"q":[0,0,0,1]}]}'.to_utf8_buffer())
	no.call("a trail with one point", func(_f, j, _i): j.trails[0].pts = [[0, 0]]); no.call("a trail across the world", func(_f, j, _i): j.trails[0].pts = [[-900, -900], [900, 900]]); no.call("too much water", func(_f, j, _i): j.water = [[0, 0, 900, 900, 5]]); no.call("water outside", func(_f, j, _i): j.water = [[-1, 1000, 900, 90, 5]])
	no.call("a clearing as big as the map", func(_f, j, _i): j.clear = [[0, 0, 900]]); no.call("ground that is not ours", func(f, _j, _i): f["ground.bin"] = PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13])); no.call("ground cut short", func(f, _j, _i): f["ground.bin"] = good["ground.bin"].slice(0, 60)); no.call("ground that unpacks to too much", func(f, _j, _i): var b: PackedByteArray = good["ground.bin"].duplicate(); b.encode_u32(4, 0x7fffffff); f["ground.bin"] = b)
	no.call("a mountain", func(f, _j, _i): var a := "HRG1".to_ascii_buffer(); a.resize(8 + 514); a.encode_u16(4, 1); a.encode_s16(10, 30000); var b := "HRZ1".to_ascii_buffer(); b.resize(8); b.encode_u32(4, a.size()); b.append_array(a.compress(FileAccess.COMPRESSION_DEFLATE)); f["ground.bin"] = b)
	var tricks := [["path tricks", {"../../evil.gd": "x", "a/pack.json": "{}"}], ["a drive letter", {"C:/x/pack.json": "{}"}], ["no pack inside", {"readme.txt": "hi"}], ["two packs", {"a/pack.json": "{}", "b/pack.json": "{}"}]]; DirAccess.make_dir_recursive_absolute(MapPacks.IN)
	for t in tricks:
		var z := ZIPPacker.new(); z.open("user://maps_import/bad.zip"); for k in t[1]: z.start_file(k); z.write_file(t[1][k].to_utf8_buffer()); z.close_file()
		z.close(); var got := MapPacks.import("user://maps_import/bad.zip"); ok("refused .zip: " + t[0], got.wrong != "", got.wrong)
	var z := ZIPPacker.new(); z.open("user://maps_import/bomb.zip"); z.start_file("a/pack.json"); var zero := PackedByteArray(); zero.resize(40000000); z.write_file(zero); z.close_file(); z.close(); var got := MapPacks.import("user://maps_import/bomb.zip"); ok("refused .zip: a small file that unpacks to 40 MB", got.wrong != "", got.wrong); var f := FileAccess.open("user://maps_import/junk.zip", FileAccess.WRITE); f.store_buffer(good["things.json"].slice(0, 4000)); f.close(); got = MapPacks.import("user://maps_import/junk.zip"); ok("refused .zip: not a .zip", got.wrong != "", got.wrong); ok("nothing got out of its folder", not FileAccess.file_exists("user://evil.gd") and not DirAccess.dir_exists_absolute("user://evil"))
	DirAccess.make_dir_recursive_absolute("user://maps/broken_one"); f = FileAccess.open("user://maps/broken_one/pack.json", FileAccess.WRITE); f.store_string("{{{"); f.close(); f = FileAccess.open(MapPacks.ON, FileAccess.WRITE); f.store_string('["broken_one", "../x", 5, null]'); f.close(); main.packs.play(); ok("a broken pack that is switched on is left out", main.packs.loaded.is_empty()); main.menu.show_maps(); await frames(3); ok("and the page says why", MapPacks.list().any(func(l): return l.id == "broken_one" and l.wrong != "")); main.menu.show_title(); MapPacks.erase("broken_one")
	# the edge of what one may have
	for q in 200:
		seed(q); var b := {}
		for k in good: b[k] = good[k].duplicate()
		var k: String = b.keys()[randi() % b.size()]
		for e in 6: b[k][randi() % b[k].size()] = randi() % 256
		MapPacks.parse(b)
	ok("200 packs with random damage did not crash it", true)

## Two packs at once, on and off in any order.
func two(id: String) -> void:
	main.packs.clear(); var bare_: Dictionary = print_of(true); MapPacks.set_on(id, true); MapPacks.set_on("penny_loop", true); main.packs.play(); var a: Dictionary = print_of(true); MapPacks.set_on(id, false); main.packs.play(); ok("one of two packs goes, the other stays", main.side.find("Penny Loop") >= 0 and main.side.list.size() == 53); MapPacks.set_on(id, true); main.packs.play(); var d := differ(a, print_of(true)); ok("switched on in another order it is the same world", d in ["", "logs"], d); MapPacks.set_on(id, false); MapPacks.set_on("penny_loop", false); main.packs.play(); d = differ(bare_, print_of(true)); ok("and off again it is the old map", d in ["", "logs"], d)
## As full as a pack can be: how long does the work take?
func big() -> void:
	var p := MapPacks.fresh("Big"); var r := RandomNumberGenerator.new(); r.seed = 3; var names := MapPacks.shapes().keys(); var kinds: Array = MapPacks.types().tires.keys(); var q := [0.0, 0.0, 0.0, 1.0]
	for k in MapPacks.LIMITS.rock: p.things.append({"k": "rock", "t": names[k % names.size()], "at": [100.0 + r.randf() * 260.0, 0.1, 40.0 + r.randf() * 260.0], "q": q, "s": [0.6, 0.5, 0.6]})
	for k in MapPacks.LIMITS.tire: p.things.append({"k": "tire", "t": kinds[k % kinds.size()], "at": [100.0 + r.randf() * 60.0, 0.3, 40.0 + r.randf() * 60.0], "q": q})
	for k in MapPacks.LIMITS.log: p.things.append({"k": "log", "t": "pine", "at": [100.0 + r.randf() * 260.0, 0.2, 40.0 + r.randf() * 260.0], "q": q, "s": [0.2, 5.0], "root": false, "seed": float(k)})
	for x in 30: for z in 30: var t := PackedInt32Array(); t.resize(256); t.fill(150); p.ground[Vector2i(33 + x, 33 + z)] = t
	var t0 := Time.get_ticks_msec(); ok("a full pack can be written", MapPacks.write(p) == "", MapPacks.parse(MapPacks.to_files(p)).wrong); var t1 := Time.get_ticks_msec(); MapPacks.set_on(p.id, true); main.packs.play(); var t2 := Time.get_ticks_msec(); ok("and played", main.packs.things.size() == MapPacks.LIMITS.rock + MapPacks.LIMITS.tire + MapPacks.LIMITS.log, "write %d ms, load %d ms" % [t1 - t0, t2 - t1]); MapPacks.set_on(p.id, false); main.packs.play(); await edit(MapPacks.read(MapPacks.dir_of(p.id)).pack)
	var slow := {}; var time := func(nm: String, f: Callable) -> void: var t := Time.get_ticks_usec(); f.call(); slow[nm] = maxf(slow.get(nm, 0.0), (Time.get_ticks_usec() - t) / 1000.0)
	ed.use("ground"); ed.opt.ground_size = 40.0; var c := ground(220, 160); ed.aim = {"ok": true, "pos": c, "ground": c, "thing": 0}; time.call("start of a stroke", func(): ed.brush.start()); for k in 40: time.call("biggest brush, each step", func(): ed.brush.paint(0.016)); ed.layer._process(0.0)
	var bx := ed.brush._box(c, 40.0); time.call("  heights", func(): ed.layer._heights(bx, ed.brush.live)); time.call("  tiles", func(): ed.layer._tile(Vector2i(8, 8))); time.call("  boxes", func(): ed.layer._fit_boxes()); time.call("  picture", func(): ed.layer._show_heights())
	time.call("end of a stroke", func(): ed.brush.finish()); while ed.layer.busy(): time.call("trees and rocks following, each frame", func(): ed.layer._process(0.0))
	ed.use("pick"); var k0: int = ed.layer.things.keys()[5]; for k in 10: time.call("moving a rock", func(): ed.change("x", {k0: ed.tidy({"k": "rock", "t": "boulder_a", "at": [220.0 + k * 0.1, 0.1, 160.0], "q": q, "s": [1.0, 1.0, 1.0]})}))
	time.call("undo", func(): ed.step(true)); time.call("save", func(): ed.save()); time.call("finding what the mouse is on", func(): ed.thing_hit(ed.eye, ed.way())); time.call("check", func(): MapCheck.look(ed)); print("      milliseconds at worst: ", slow); ed.leave(); await wait(3); MapPacks.erase(p.id)

# ---------- the pack that comes with the game, and pictures
## Paint with the brush along some places, as a hand would.
func stroke(tool: String, pts: Array, n := 14) -> void:
	ed.use(tool); ed.main.using_pad = true
	for i in pts.size():
		var p := ground(pts[i][0], pts[i][1]); ed.look_from(p + Vector3(0, 22, 10), p); await frames(2)
		if i == 0: ed.press(false)
		await frames(n)
	ed.release(); await frames(2)
func put(o: Dictionary) -> int: var k := ed.number(); ed.change("put", {k: MapEditor.tidy(o)}); return k
func build_example() -> void:
	ed._rng.seed = 11; ed.opt.ground = "up"; ed.opt.ground_size = 15.0; ed.opt.power = 0.55; await stroke("ground", [[64, -66]], 34); ed.opt.ground = "smooth"; await stroke("ground", [[64, -66]], 12)
	ed.opt.mud_size = 4.5; ed.opt.mud_deep = 0.25; await stroke("mud", [[36, -57], [32, -58.5]], 8); ed.opt.water_size = 7.0; ed.opt.water_deep = 0.4; await stroke("water", [[2, -62]], 20)
	var t := {"name": "Penny Loop", "stars": 2.0, "width": 3.4, "pts": [[62.0, -94.0], [70.0, -80.0], [63.0, -65.0], [47.0, -57.0], [34.0, -58.0], [19.0, -61.0], [3.0, -62.0], [-8.0, -72.0], [-6.0, -86.0]]}; ed.trail = ed.number(); ed.change_trail("start a trail", ed.trail, t); ed.brush.level_trail(ed.trail); await wait(2)
	ed.use("stamp"); ed.opt.stamp = "rocks"; ed.opt.stamp_size = 4.0; ed.opt.many = 0.6; ed.opt.high = 0.2; ed.aim = {"ok": true, "pos": ground(18.5, -61), "thing": 0}; ed._stamp(); ed.opt.stamp = "tires"; ed.opt.tire = "tractor"; ed.opt.stamp_size = 3.2; ed.opt.many = 0.5; ed.aim.pos = ground(-7.5, -76.0); ed._stamp(); ed.opt.stamp = "loose"; ed.opt.tire = "mudder"; ed.opt.stamp_size = 2.2; ed.opt.many = 0.4; ed.aim.pos = ground(42, -51); ed._stamp()
	ed.use("log"); for q in [[50.5, -58.6, 60.0, 0.14, 4.6], [47.4, -57.2, 65.0, 0.17, 5.0], [26.0, -66.5, 95.0, 0.26, 6.5]]: ed.opt.turn = q[2] - 90.0; ed.opt.thick = q[3]; ed.opt.length = q[4]; ed.aim.pos = ground(q[0], q[1]); ed._put_one()
	ed.use("rock"); for q in [[14.0, -55.5, 1.5], [22.5, -66.6, 1.1], [57.0, -72.5, 1.7], [75.0, -73.0, 1.4], [40.6, -61.8, 0.9], [8.5, -69.0, 1.2]]: ed.opt.shape = "any"; ed.opt.size = q[2]; ed.aim.pos = ground(q[0], q[1]); ed._put_one()
	ed.use("sign"); ed.opt.planked = false; ed.opt.turn = 150.0; ed.opt.text = "Penny Loop Mind the pond"; ed.aim.pos = ground(57.5, -91.0); ed._put_one(); ed.opt.turn = 200.0; ed.opt.text = "Rocks! Go slow"; ed.aim.pos = ground(27.0, -54.4); ed._put_one(); ed.use("pick"); ed.layer.finish(); await frames(4)
func example() -> void:
	var p := MapPacks.fresh("Penny Loop"); p.id = "penny_loop"; await edit(p); await build_example(); ed.info.about = "A small loop behind camp with a hill, a mud hole, rocks, a pond and tires. Open it to see how a pack is made."; ed.info.author = "Hollow Ridge"
	for a in MapCheck.look(ed): print("CHECKER ", a.bad, " ", a.text)
	print("example: ", MapPacks.write(ed.layer.pack(ed.info), "res://maps"), " ", MapPacks.hash_of(ed.layer.pack(ed.info)))
func pictures(dir: String) -> void:
	await wait(5); main.jobs.quiet = true; var only := bot.arg("only").split(",", false); var snap := func(nm: String) -> void:
		if not only.is_empty() and not nm in only: return
		await frames(6); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/map_" + nm + ".png"); print("shot ", nm)
	var mouse := func(p: Vector3) -> void: main.using_pad = false; var q: Vector2 = main.cam.unproject_position(p); Input.warp_mouse(q); var m := InputEventMouseMotion.new(); m.position = q; m.global_position = q; m.relative = Vector2(5, 0); Input.parse_input_event(m); await frames(3)
	if bot.arg("only") == "playing,map": await playing(snap); get_tree().quit(); return
	if bot.arg("only") in ["together", "combine"]: only.clear(); await together_pictures(snap, mouse); get_tree().quit(); return
	if bot.arg("only") == "typed": only.clear(); await typed_pictures(snap); get_tree().quit(); return
	if bot.arg("only") == "gone": only.clear(); await gone_pictures(snap, mouse); get_tree().quit(); return
	if bot.arg("only") == "build": only.clear(); await build_pictures(snap, mouse); get_tree().quit(); return
	if bot.arg("only") == "load": only.clear(); await build_load(snap); get_tree().quit(); return
	if bot.arg("only") == "poses": only.clear(); await pose_pictures(snap, mouse); get_tree().quit(); return
	if bot.arg("only") == "depth": only.clear(); await edit(MapPacks.read(MapPacks.dir_of("penny_loop")).pack); main.using_pad = false; await depth_pictures(snap, mouse); get_tree().quit(); return
	main.using_pad = false; await snap.call("title"); main.menu.show_maps(); await snap.call("packs"); var got := MapPacks.read(MapPacks.dir_of("penny_loop")); var p: Dictionary = got.pack; p.id = "penny_copy"; await edit(p); main.using_pad = false; main.save.up = {"ridgeback": {"lift": 1, "tires": 2}}
	ed.look_from(Vector3(34, 46, -14), Vector3(32, 14, -64)); ed.ui.guide(0); await mouse.call(ground(34, -50)); await snap.call("guide"); ed.ui._step = -1; ed.ui._guide_look()
	ed.use("rock"); ed.opt.size = 1.3; ed.look_from(Vector3(24, 24, -44), ground(19, -61)); await frames(3); await mouse.call(ground(13, -60)); await snap.call("rock")
	ed.use("pick"); var rk: int = ed.layer.things.keys().filter(func(k): return ed.layer.things[k].k == "rock" and ed.layer.things[k].s[0] > 1.0)[0]; ed.sel = [rk]; ed.ui.build(); await mouse.call(ground(21, -57)); await snap.call("pick")
	ed.use("stamp"); ed.opt.stamp_size = 5.0; ed.opt.many = 0.8; await mouse.call(ground(30, -67)); await snap.call("stamp"); ed.press(false); ed.release(); await snap.call("stamped"); ed.step(true)
	ed.use("ground"); ed.opt.ground = "up"; ed.opt.power = 0.8; ed.look_from(Vector3(30, 34, -18), ground(34, -72)); await frames(3); await mouse.call(ground(34, -76)); ed.press(false); await dab(34); await snap.call("ground"); ed.release()
	ed.use("mud"); ed.opt.mud_deep = 0.4; await mouse.call(ground(24, -72)); ed.press(false); await dab(20); await snap.call("mud"); ed.release(); ed.use("water"); ed.opt.water_deep = 0.8; await mouse.call(ground(44, -68)); ed.press(false); await dab(20); await snap.call("water"); ed.release()
	ed.use("trail"); ed.look_from(Vector3(40, 52, -18), ground(33, -66)); await frames(2); ed.trail = ed.layer.trails.keys()[0]; ed.ui.build(); await mouse.call(ground(6, -94)); await snap.call("trail"); ed.cancel()
	ed.snap = 2; ed.use("tire"); ed.look_from(Vector3(-2, 21, -66), ground(-8, -76)); await frames(3); await mouse.call(ground(-3, -73)); await snap.call("grid"); ed.snap = 0; ed.ui.menu(); await snap.call("menu"); ed.layer.put_trail(900, {"name": "Too Bold", "stars": 1.0, "width": 3.2, "pts": [[560.0, -431.0], [598.0, -470.0]]}); ed.layer.put_trail(901, {"name": "Wet Start", "stars": 1.0, "width": 3.2, "pts": [[40.0, 95.0], [90.0, 95.0]]}); ed.layer.draw_trails(); ed.ui.check(); await snap.call("check"); ed.layer.put_trail(900, null); ed.layer.put_trail(901, null); ed.layer.draw_trails(); ed.ui.keys(); await snap.call("keys"); ed.ui.names(); await snap.call("names"); ed.ui.shut()
	await depth_pictures(snap, mouse)
	main.using_pad = true; ed.use("log"); ed.look_from(Vector3(48, 24, -48), ground(40, -60)); ed.ui.guide(1); await snap.call("pad"); ed.ui._step = -1; ed.ui._guide_look()
	ed.use("pick"); ed.look_from(ground(14, -61.3) + Vector3(0, 2.2, 0), ground(20, -61) + Vector3(0, 1.5, 0)); main.using_pad = false; ed.drive(); await wait(150); main.truck.handbrake = true; await snap.call("drive"); ed.stop_drive(); await snap.call("back"); ed.undo.clear(); ed.saved_at = 0; ed.leave(); await frames(4)
	await playing(snap); get_tree().quit()
func playing(snap: Callable) -> void:
	MapPacks.set_on("penny_loop", true); main.packs.play(); main.menu._go(); await wait(10); main.truck.place(ground(29, -59.4) + Vector3.UP, 1.2, Vector3.UP); await wait(70); await snap.call("playing"); main.menu.show_map(); await snap.call("map")

## Paint on without drawing every step: a computer without a graphics card needs seconds for each picture.
func dab(n: int) -> void:
	for q in n: ed.brush.paint(0.03)
	await frames(2)

## The kinds of mud: painted, undone, kept, refused when wrong, and two packs together: -- --mapedit --only=kinds
func kinds() -> void:
	var W: World = main.world; var M: Mud = W.mud; var start: Dictionary = print_of(true); var wet0 := M.soups.size(); var home := M.points.size(); await edit(MapPacks.fresh("Kinds")); var L := ed.layer; L.set_bare([[30.0, -58.0, 30.0]]); L.finish()
	ed.use("mud"); ok("the Mud tool has a row for the kind", ed.ui.rows.any(func(r): return r.name == "Kind" and r.list.size() == Mud.NAMES.size())); var card := func(x: float, z: float) -> String: return ed.depth_info(ground(x, z)).kind
	ed.opt.mud_size = 6.0; ed.opt.mud_deep = 0.55; ed.opt.mud_kind = "sticky"; await stroke("mud", [[20, -58]], 14); ok("sticky mud is painted", M.place(20, -58).x > 0.9 and M.hole(20, -58) > 0.4 and card.call(20, -58) == "sticky", str(M.place(20, -58)))
	ed.opt.mud_kind = "puddle"; await stroke("mud", [[42, -58]], 14); var deep: float = W.water_depth(Vector3(42, W.height(42, -58), -58)); ok("a thick puddle fills itself", M.place(42, -58).y > 0.9 and deep > 0.15 and M.thick(42, -58) < M.hole(42, -58) * 0.6, "%.2f m of it stands over the hard ground" % deep)
	ed.step(true); ok("undo takes it away", M.place(42, -58).y == 0.0 and M.soups.size() == wet0 and M.hole(42, -58) == 0.0); ed.step(false); ok("redo brings it back", M.place(42, -58).y > 0.9 and M.soups.size() > wet0)
	var P := L.pack(ed.info); var files := MapPacks.to_files(P); var back := MapPacks.parse(files); ok("kept in the pack", back.wrong == "" and back.pack.mud_kinds == P.mud_kinds and P.mud_kinds.size() > 20 and words(back.pack) == words(P), "%s, %d points" % [back.wrong, P.mud_kinds.size()]); ok("such a pack is format 5, others stay as they were", MapPacks.format_of(P) == 5 and words(MapPacks.read("res://maps/penny_loop").pack) == "6e98f15d61d9e497")
	ed.opt.mud_kind = "mud"; await stroke("mud", [[42, -58]], 14); ok("painting plain mud over it makes it plain", M.place(42, -58).y < 0.05, str(M.place(42, -58)))
	for bad in [["a name nobody knows", {"quicksand": [[1, 1, 1, 1]]}], ["outside the map", {"sticky": [[1020, 5, 9, 1]]}], ["too much", {"sticky": [[0, 0, 200, 200]]}], ["no list", {"sticky": 4}], ["words", ["sticky"]], ["half a block", {"sticky": [[1, 2]]}]]:
		var t: Dictionary = JSON.parse_string(files["things.json"].get_string_from_utf8()); t.mud_kinds = bad[1]; var f := files.duplicate(); f["things.json"] = JSON.stringify(t).to_utf8_buffer(); ok("refused: " + bad[0], MapPacks.parse(f).wrong != "", MapPacks.parse(f).wrong)
	var A: Dictionary = P.duplicate(true); A.id = "aa_one"; var B := MapPacks.fresh("Two"); B.id = "bb_two"; var k: Vector2i = P.mud_kinds.keys()[0]; B.mud_kinds = {k: 5}; var T := PackCombine.in_order([A, B]); var sp := PackCombine.look(T); ok("two packs that want another kind in one spot are found", sp.size() == 1 and "mud" in sp[0].what, str(sp.size()))
	if sp.size() == 1: ok("and the one that is kept wins", PackCombine.make(T, sp, [0]).pack.mud_kinds.get(k) == A.mud_kinds[k] and PackCombine.make(T, sp, [1]).pack.mud_kinds.get(k) == 5)
	ed.leave(); await wait(3); ok("leaving puts the map back", M.points.size() == home and M.soups.size() == wet0 and differ(start, print_of(true)) in ["", "logs", "solid", "solid, logs"], differ(start, print_of(true)))

## How a plain truck does in mud of every depth. The words in the editor's legend come from this: -- --mapedit --only=sink
func sink() -> void:
	main.menu._go(); bot.active = true; main.settings.fuel = false; var L: MapLayer = main.packs; var M: Mud = main.world.mud; L.wake(); L.set_bare([[30.0, -56.0, 36.0]]); var c := L.top(30, -56)
	var r := Rect2i(int((0.0 + World.HALF) / 2.0), int((-66.0 + World.HALF) / 2.0), 31, 11); L.touch(r)
	for cm in [int(bot.arg("cm"))] if bot.arg("cm") != "" else [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60]:
		for q in r.size.x * r.size.y:
			var x := r.position.x + q % r.size.x; var z := r.position.y + q / r.size.x; var i: int = z * World.N + x; var own: float = L.h0[i] + L.b0[i * M.step + 1] / 255.0 * M.full; L.dq[i] = roundi((c - own) * 100.0); L.dm[i] = roundi(cm * 0.01 / M.full * 255.0) - L.b0[i * M.step + 1] if x > r.position.x + 7 and x < r.end.x - 7 else 0
		L.reshape(r); L.wet_ground(r); L.finish(); var said := ""
		for how in [["4H through", 1, false, {}], ["4H from standing", 1, true, {}], ["4L from standing", 2, true, {}], ["4H floored, standing", 1, true, {}], ["built 4L locked, standing", 2, true, {"tires": 2, "lift": 2, "lockers": 1, "engine": 2}]]:
			main.save.up = {"ridgeback": how[3]}; main.respawn_truck(false); M.smooth_out(); var t: Truck = main.truck; t.damage = 0.0; t.mode = how[1]; t.locked = how[1] == 2 and t.level("lockers") > 0; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false
			var x0 := 30.0 if how[2] else 5.0; t.place(Vector3(x0, c + 0.95, -56), -PI / 2); await wait(300); var stood := 0.0; for w in t.wheels: stood += w.sink / 4.0
			var time := 0.0; var most := 0.0
			while time < 20.0 and t.global_position.x < 47.0:
				t.throttle = 1.0 if "floored" in how[0] else clampf((4.0 - t.speed()) * 0.6 + 0.2, 0.0, 1.0); await get_tree().physics_frame; time += 1.0 / 120.0
				for w in t.wheels: most = maxf(most, w.sink)
			said += "  | %s: %s sank %.2f, most %.2f" % [how[0], "%.0f s" % time if time < 20.0 else "STUCK at %.0f m" % (t.global_position.x - x0), stood, most]
		print("SINK %2d cm%s" % [cm, said])

## How many materials show the mud colours now.
func shown() -> int: return (main.world.mats + main.world.mud.mats).filter(func(m): return float(m.get_shader_parameter("depth_view") if m.get_shader_parameter("depth_view") != null else 0.0) > 0.5).size()
## The colour map of mud depth and the card at the pointer. `bog` was just painted.
func mud_colours(bog: Vector3) -> void:
	var W: World = main.world; var all: int = W.mats.size() + W.mud.mats.size(); ok("the Mud tool shows the depth in colours, on new mud too", ed.depth_on() and shown() == all and ed.ui._legend.visible and not W.grass_nodes.values()[0][0].visible, "%d of %d" % [shown(), all])
	var i: Dictionary = ed.depth_info(ground(bog.x, bog.z)); ok("the number at the pointer is the painted depth", absf(i.mud - ed.opt.mud_deep) < 0.02 and absf(i.mud - W.mud.thick(bog.x, bog.z)) < 0.001, "%s, %s, %s" % [MudDepth.cm(i.mud), MudDepth.inches(i.mud), MudDepth.word(i.mud)]); var had: float = ed.opt.mud_deep
	ed.opt.mud_deep = 0.5; await aim_at(bog, Vector3(0, 20, 14)); i = ed.depth_info(ed.aim.pos); ok("it says what the brush will make of it", absf(i.after - 0.5) < 0.001 and i.mud < 0.35); await pad_key(JOY_BUTTON_A); await frames(16); i = ed.depth_info(bog); ok("while painting: what it was and what it is", absf(i.was - had) < 0.02 and i.mud > 0.45, "was %s, now %s" % [MudDepth.cm(i.was), MudDepth.cm(i.mud)]); await pad_key(JOY_BUTTON_A, false); ed.step(true); ed.redo.clear(); ed.opt.mud_deep = had
	var bad := 0; var seen := 0; var worst := 0.0      # the map's own mud
	for k in range(0, World.N * World.N, 97):
		var g: int = ed.layer.b0[k * W.mud.step + 1]; var x := k % World.N * 2.0 - World.HALF; var z := k / World.N * 2.0 - World.HALF
		if g == 0 or ed.layer.dm[k] != 0 or absf(x) > 980.0 or absf(z) > 980.0: continue
		seen += 1; var d := absf(ed.depth_info(ground(x, z)).mud - g / 255.0 * W.mud.full); worst = maxf(worst, d); bad += int(d > 0.002)
	ok("the map's own mud is measured too", seen > 20 and bad == 0, "%d places, off by %.4f m at most" % [seen, worst])
	var truck: Dictionary = Truck.TRUCKS.ridgeback; i = ed.depth_info(ground(bog.x, bog.z)); ok("a parked tire sinks as the mud rules say", i.sink > 0.05 and i.sink <= i.mud and i.radius == float(truck.radius), "%s of %s" % [MudDepth.cm(i.sink), MudDepth.cm(i.mud)])
	main.using_pad = false; await key(KEY_B); ok("B switches the colours off", not ed.depth_on() and shown() == 0); await key(KEY_B); ed.use("rock"); ok("B keeps them for the other tools too", ed.depth_on() and shown() == all); ed.depth(); ok("and off", shown() == 0); var t := Time.get_ticks_usec(); ed.depth(); var ms := (Time.get_ticks_usec() - t) / 1000.0; ok("switching is quick", ms < 60.0, "%.1f ms" % ms); ed.depth(); main.using_pad = true; ed.use("mud"); var r := ed.ui.rows.map(func(q): return q.name).find("Depth colours"); ed.ui.row = r; await tap(JOY_BUTTON_DPAD_RIGHT); ok("the controller has it in the Mud panel", r >= 0 and shown() == 0); await tap(JOY_BUTTON_X); ok("and back on", shown() == all)
	i = ed.depth_info(ground(30.0, 95.0)); ok("water is measured", i.water > 0.5, MudDepth.cm(i.water))

func together_pictures(snap: Callable, mouse: Callable) -> void:
	var ab := pair(); ab[0].name = "Alex's half"; ab[1].name = "Sam's half"
	for p in ab: MapPacks.write(p)
	main.using_pad = false; CombinePage.ids = ["zz_mine", "aa_yours"]; CombinePage.show(main.menu); await snap.call("combine_choose"); await CombinePage.look(main.menu); CombinePage.turn(0, 1); CombinePage.meet(main.menu); await snap.call("combine_spots"); main.menu.show_maps(); await snap.call("combine_page")
	if bot.arg("only") == "combine":
		await edit(MapPacks.read(MapPacks.dir_of("penny_loop")).pack); main.using_pad = false; await depth_pictures(snap, mouse); return
	await edit(MapPacks.read("user://maps/zz_mine").pack); main.using_pad = false; ed.show_others(["aa_yours"]); ed.use("ground"); ed.opt.ground_size = 7.0; ed.look_from(Vector3(24, 38, -24), ground(26, -60)); await frames(3); await mouse.call(ground(48, -60)); ed.press(false); await dab(4); await snap.call("others"); ed.release()
	ed.use("rock"); ed.look_from(Vector3(-36, 24, -36), ground(-40, -62)); await frames(3); await mouse.call(ground(-34, -52)); await snap.call("others_near"); ed.ui.other_packs(); await snap.call("others_page")
func pose_pictures(snap: Callable, mouse: Callable) -> void:
	await edit(MapPacks.fresh("Turned things")); main.using_pad = false; var c := ground(30, -58); ed.layer.set_bare([[30.0, -58.0, 13.0]]); var ks := []
	for q in [["rock", {"shape": "block_a", "size": 1.3, "wild": 0}, 25.0, 15.0, -20.0, 0.4, -3.2], ["log", {"fixed": true, "length": 4.5, "thick": 0.28}, 60.0, 24.0, 0.0, 0.25, 0.4], ["tire", {"soft": true, "flat": false}, 20.0, 0.0, 24.0, 0.35, 3.0], ["sign", {"text": "Mind the rock"}, 10.0, 0.0, 12.0, 0.12, 5.4]]: ed.use(q[0]); ed.opt.merge(q[1], true); ed.opt.turn = q[2]; ed.opt.tip = q[3]; ed.opt.roll = q[4]; ed.opt.under[q[0]] = q[5]; ed.aim = {"ok": true, "pos": ground(c.x + q[6], c.z), "thing": 0}; ed._put_one(); ks.append(ed.layer.things.keys()[-1])
	ed.layer.finish(); ed.use("pick"); ed.sel = [ks[0]]; ed.pose.chosen(); ed.ui.build(); var at := ed.layer.place_of(ed.layer.things[ks[0]]).origin; ed.look_from(at + Vector3(2.6, 3.0, 5.2), at + Vector3(1.2, 0, 0)); await frames(3); await mouse.call(at + Vector3(0, 2.2, 0)); await snap.call("pose_rock")
	var g := {"part": 0, "c": ed.pose.middle(), "was": {ks[0]: ed.layer.things[ks[0]]}, "sum": 0.0, "flat": false, "push": Vector2(100, 0), "last": Vector2.ZERO, "label": "turn"}; ed._drag = g; ed.hold = false; ed.pose.pull(g, Vector2(60, 0), false); await snap.call("pose_drag"); ed._end_drag(); ed.step(true)
	ed.sel = [ks[2]]; ed.pose.chosen(); ed.ui.build(); at = ed.layer.place_of(ed.layer.things[ks[2]]).origin; ed.look_from(at + Vector3(-3.0, 2.6, 5.0), at); await frames(3); await snap.call("pose_tire"); ed.sel = [ks[3]]; ed.pose.chosen(); ed.ui.build(); at = ed.layer.place_of(ed.layer.things[ks[3]]).origin; ed.look_from(at + Vector3(-2.0, 3.0, 7.0), at + Vector3.UP); await frames(3); await snap.call("pose_sign")
	ed.sel = ks; ed.pose.chosen(); ed.ui.build(); ed.look_from(c + Vector3(1, 6, 10), c); await frames(3); await snap.call("pose_all"); ed.use("stamp"); ed.opt.stamp_wild = true; ed.opt.stamp = "rocks"; ed.opt.high = 0.35; ed.ui.build(); ed.aim = {"ok": true, "pos": ground(c.x, c.z + 4), "thing": 0}; ed._stamp(); ed.layer.finish(); ed.use("rock"); ed.opt.wild = 0; ed.opt.under.rock = 0.4; ed.ui.build(); ed.look_from(c + Vector3(1, 4, 11), c + Vector3(0, 0, 3)); await frames(3); await mouse.call(ground(c.x + 5, c.z + 5)); await snap.call("pose_stamp")
func depth_pictures(snap: Callable, mouse: Callable) -> void:
	ed.use("mud"); ed.opt.mud_deep = 0.5; ed.opt.mud_size = 6.0; ed.ui.build(); ed.look_from(Vector3(34, 31, -34), ground(33, -58)); await frames(3); await mouse.call(ground(33, -58)); await snap.call("depth_before"); ed.press(false); await dab(12); await snap.call("depth_paint"); ed.release(); await mouse.call(ground(26, -56.5)); await snap.call("depth_after")
	var b := Vector3(-334, 0, 42); b = ground(b.x, b.z); ed.use("rock"); ed.opt.size = 0.6; if not ed.depth_on(): ed.depth()
	ed.look_from(b + Vector3(10, 26, 26), b); await frames(3); await mouse.call(b); await snap.call("depth_bog"); ed.depth(); await snap.call("depth_off")
	ed.use("water"); ed.look_from(ground(2, -62) + Vector3(0, 11, 14), ground(2, -62)); await frames(3); await mouse.call(ground(2, -62)); await snap.call("depth_pond")

# ---------- two people on one map: packs combined, and the work of others shown while editing
## A hill (or hole) of `high` cm around a place, as a brush would leave it.
func bump_in(p: Dictionary, part: String, x: float, z: float, r: float, high: int) -> void:
	var cx := (x + World.HALF) / 2.0; var cz := (z + World.HALF) / 2.0
	for a in range(int(cx - r / 2.0), int(cx + r / 2.0) + 2): for b in range(int(cz - r / 2.0), int(cz + r / 2.0) + 2):
		var v := roundi(high * (1.0 - smoothstep(0.2, 1.0, Vector2(a - cx, b - cz).length() * 2.0 / r)))
		if v == 0: continue
		var k := Vector2i(a / 16, b / 16)
		if not p[part].has(k): var t := PackedInt32Array(); t.resize(256); p[part][k] = t
		p[part][k][(b % 16) * 16 + a % 16] = v
func rock_in(p: Dictionary, x: float, z: float, t := "boulder_a") -> void: p.things.append({"k": "rock", "t": t, "at": [x, 0.1, z], "q": [0.0, 0.0, 0.0, 1.0], "s": [0.6, 0.5, 0.6]})
## Two people: a trail each, far apart, and one place where both dug and put rocks.
func pair() -> Array:
	var a := MapPacks.fresh("My half"); a.id = "zz_mine"; a.author = "Alex"; var b := MapPacks.fresh("Your half"); b.id = "aa_yours"; b.author = "Sam"
	a.trails.append({"name": "Alex Way", "stars": 2.0, "width": 3.2, "pts": [[70.0, -70.0], [90.0, -62.0], [110.0, -72.0], [130.0, -66.0]]}); b.trails.append({"name": "Sam Road", "stars": 1.0, "width": 3.2, "pts": [[-20.0, -62.0], [-40.0, -70.0], [-60.0, -64.0]]})
	bump_in(a, "ground", 30, -62, 24, 300); bump_in(b, "ground", 44, -62, 20, -180); bump_in(a, "ground", 100, -66, 16, 90); bump_in(b, "ground", -45, -66, 16, 70); bump_in(a, "mud", 26, -50, 10, 90); bump_in(b, "mud", 31, -50, 10, 120)
	for q in 8: rock_in(a, 80.0 + q * 5.0, -58.0); rock_in(b, -30.0 - q * 4.0, -58.0)
	rock_in(a, 38.0, -62.0); rock_in(b, 39.5, -62.0, "slab_a"); rock_in(b, 100.0, -67.0, "slab_b"); a.things.append({"k": "tire", "t": "tractor", "at": [60.0, 0.3, -54.0], "q": [0.0, 0.0, 0.7071, 0.7071]}); b.things.append({"k": "loose", "t": "small", "at": [-10.0, 0.2, -54.0], "q": [0.0, 0.0, 0.0, 1.0]})
	for x in 4: for z in 4: a.water[Vector2i(560 + x, 480 + z)] = 60.0; b.water[Vector2i(500 + x, 480 + z)] = 61.0
	return [a, b]
func height_cm(p: Dictionary, x: float, z: float) -> int: var a := roundi((x + World.HALF) / 2.0); var b := roundi((z + World.HALF) / 2.0); var k := Vector2i(a / 16, b / 16); return p.ground[k][(b % 16) * 16 + a % 16] if p.ground.has(k) else 0
func together() -> void:
	var W: World = main.world; var start: Dictionary = print_of(true); var ab := pair()
	for p in ab: var e := MapPacks.write(p); if e != "": ok("test pack", false, e)
	var P: Array = PackCombine.in_order([MapPacks.read("user://maps/zz_mine").pack, MapPacks.read("user://maps/aa_yours").pack]); var B: Dictionary = P[0]; var A: Dictionary = P[1]; var hs := [words(P[0]), words(P[1])]
	# ---- combine
	var spots := PackCombine.look(P); ok("it finds where both worked", spots.size() >= 2 and spots.any(func(s): return "ground" in s.what and "things" in s.what) and spots.any(func(s): return "mud" in s.what) and spots.all(func(s): return absf(s.at[0]) < 140.0), str(spots.map(func(s): return "%s at %d, %d" % [PackCombine.words(s), s.at[0], s.at[1]])))
	var both := []; both.resize(spots.size()); both.fill(PackCombine.BOTH); var C: Dictionary = PackCombine.make(P, spots, both); var c: Dictionary = C.pack; c.id = "cc_both"; ok("one pack with everything, and both names", C.wrong.is_empty() and c.things.size() == A.things.size() + B.things.size() and c.trails.size() == 2 and c.water.size() == 32 and c.author == "Sam and Alex", c.author)
	var again := PackCombine.in_order([A, B]); var c2: Dictionary = PackCombine.make(again, PackCombine.look(again), both).pack; ok("the order you choose them in does not matter", words(c2) == words(c)); ok("it can be written", MapPacks.write(c) == "")
	MapPacks.set_on("zz_mine", true); MapPacks.set_on("aa_yours", true); main.packs.play(); var two_on: Dictionary = print_of(true); MapPacks.set_on("zz_mine", false); MapPacks.set_on("aa_yours", false); MapPacks.set_on("cc_both", true); main.packs.play(); var d := differ(two_on, print_of(true)); ok("the combined pack is the same world as both packs together", d in ["", "logs"], d); MapPacks.set_on("cc_both", false); main.packs.play()
	var hole := 40.0; ok("both: the ground adds up", height_cm(c, hole, -62) == height_cm(A, hole, -62) + height_cm(B, hole, -62) and height_cm(A, hole, -62) != 0 and height_cm(B, hole, -62) != 0, "%d and %d make %d cm" % [height_cm(A, hole, -62), height_cm(B, hole, -62), height_cm(c, hole, -62)])
	for who in [0, 1]:
		var keep := []; keep.resize(spots.size()); keep.fill(who)
		var K: Dictionary = PackCombine.make(P, spots, keep).pack; var mine: Dictionary = P[who]; var other: Dictionary = P[1 - who]; var here := func(o: Dictionary) -> bool: return spots.any(func(s): return s.squares.has(PackCombine._at(o)))
		ok("keep %s: only that ground stays there" % mine.name, height_cm(K, hole, -62) == height_cm(mine, hole, -62)); ok("and only those things, all others stay", mine.things.all(func(o): return K.things.has(o)) and other.things.all(func(o): return K.things.has(o) != here.call(o)), "%d things" % K.things.size()); ok("both trails are there", K.trails.size() == 2)
		var cliff := 0; var most := 0
		for z in range(-90, -30, 2): for x in range(-10, 80, 2): cliff = maxi(cliff, absi(height_cm(K, x, z) - height_cm(K, x + 2, z))); most = maxi(most, maxi(absi(height_cm(A, x, z) - height_cm(A, x + 2, z)), absi(height_cm(B, x, z) - height_cm(B, x + 2, z))))
		ok("no cliff at the edge of the spot", cliff <= most * 2, "steepest step %d cm, before %d cm" % [cliff, most])
	var twin := A.duplicate(true); twin.id = "bb_copy"; var T := PackCombine.in_order([A, twin]); var ts := PackCombine.look(T); var tw: Dictionary = PackCombine.make(T, ts, []).pack; tw.things.sort_custom(func(x, y): return str(x) < str(y)); var a2 := A.duplicate(true); a2.things.sort_custom(func(x, y): return str(x) < str(y)); ok("a copy of the same pack adds nothing twice", ts.is_empty() and words(tw) == words(a2))
	var three := PackCombine.in_order([A, B, MapPacks.read("res://maps/penny_loop").pack]); var s3 := PackCombine.look(three); var k3 := []; k3.resize(s3.size()); k3.fill(PackCombine.BOTH); var t3 := PackCombine.make(three, s3, k3); ok("three packs work too", t3.wrong.is_empty() and t3.pack.trails.size() == 3 and MapPacks.parse(MapPacks.to_files(t3.pack)).wrong == "", "%d spots" % s3.size())
	var fat := A.duplicate(true); fat.id = "dd_fat"
	for q in 1495: rock_in(fat, -300.0 + q * 0.2, 300.0)
	var F := PackCombine.make([B, fat], [], []); ok("too much is explained", F.wrong.size() == 1 and "one pack can hold 1500" in F.wrong[0], str(F.wrong)); var z := MapPacks.export_zip("cc_both"); var hc := words(c); MapPacks.erase("cc_both"); ok("export and import of the combined pack", z[1] == "" and MapPacks.import(z[0]).wrong == "" and words(MapPacks.read("user://maps/cc_both").pack) == hc); MapPacks.erase("cc_both")
	main.menu.show_maps(); CombinePage.ids = ["zz_mine", "aa_yours"]; CombinePage.show(main.menu); await frames(2); CombinePage.look(main.menu); await frames(5); var n0 := MapPacks.list().size(); ok("the page shows the spots", CombinePage.spots.size() == spots.size() and main.menu.page == "map_in"); CombinePage.turn(0, 1); ok("a press changes whose work stays", CombinePage.keep[0] != PackCombine.BOTH); CombinePage.make(main.menu); await frames(3); var made := MapPacks.list().filter(func(l): return l.name == "Your half + My half"); ok("and makes the pack", MapPacks.list().size() == n0 + 1 and made.size() == 1 and main.menu.page == "maps"); if made.size() > 0: MapPacks.erase(made[0].id)
	ok("the two packs are untouched", words(MapPacks.read("user://maps/zz_mine").pack) == hs[1] and words(MapPacks.read("user://maps/aa_yours").pack) == hs[0]); main.menu.show_title(); d = differ(start, print_of(true)); ok("and so is the map", d in ["", "logs"], d)
	# ---- the work of others, while editing
	main.packs.clear(); await edit(MapPacks.read("user://maps/zz_mine").pack); var L := ed.layer; L.finish(); var alone: Dictionary = print_of(true); var h := words(L.pack(ed.info)); ed.show_others(["aa_yours", ed.info.id]); L.finish()
	ok("the pack of the other is seen", L.theirs.size() == 1 and L.their_things.size() == B.things.size() and main.side.find("Sam Road") >= 0 and absf(L.lift(41, -61) - height_cm(c, 41, -61) * 0.01) < 0.001 and L.their_edges.size() > 0); await wait(2)
	var ray: Dictionary = W.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ground(-30, -58) + Vector3.UP * 5, ground(-30, -58) + Vector3.DOWN * 2, 1)); ok("it is solid, so a test drive meets it", ray and ray.collider.has_meta("kind")); ok("nothing of it is in our pack, and nothing was changed", words(L.pack(ed.info)) == h and not ed.dirty() and ed.undo.is_empty() and ed.used("rock") == 9)
	ed.use("pick"); await aim_at(ground(-30, -58), Vector3(0, 9, 5)); await tap(JOY_BUTTON_A); ok("it cannot be chosen", ed.sel.is_empty() and "another pack" in ed.ui._toast.text, ed.ui._toast.text); await key(KEY_A, true); ok("not even with choose all", ed.sel.size() == A.things.size()); ed.cancel(); main.using_pad = true
	ed.use("ground"); ed.opt.ground = "up"; ed.opt.ground_size = 6.0; await aim_at(ground(-45, -66), Vector3(0, 20, 12)); await pad_key(JOY_BUTTON_A); ok("the brush warns on their ground", "Your half" in ed.ui._toast.text, ed.ui._toast.text); await frames(15); await pad_key(JOY_BUTTON_A, false); ok("undo of that stroke is one step", ed.undo.size() == 1); var h1 := words(L.pack(ed.info)); ok("only our part of it is kept", height_cm(L.pack(ed.info), -45, -66) > 0 and h1 != h)
	ed.ui.note(""); await aim_at(ground(100, -90), Vector3(0, 20, 12)); await pad_key(JOY_BUTTON_A); await frames(3); await pad_key(JOY_BUTTON_A, false); ok("and is quiet elsewhere", ed.ui._toast.text == "", ed.ui._toast.text); ed.step(true)
	ed.show_others([]); L.finish(); ok("hidden again: our pack is the same", words(L.pack(ed.info)) == h1 and L.their_things.is_empty()); ed.step(true); L.finish(); d = differ(alone, print_of(true)); ok("and after undo the world is ours alone", d in ["", "logs"], d); ed.step(false); ed.show_others(["aa_yours"]); ed.save(); ok("saving leaves theirs out", words(MapPacks.read("user://maps/zz_mine").pack) == h1); await key(KEY_O); ok("O hides them", L.theirs.is_empty()); await key(KEY_O); ok("and shows them", L.theirs.size() == 1); main.using_pad = true
	var t := Time.get_ticks_msec(); ed.leave(); await wait(3); d = differ(start, print_of(true)); ok("leaving puts the map back", d in ["", "logs"], "%s %d ms" % [d, Time.get_ticks_msec() - t])
	for i in ["zz_mine", "aa_yours"]: MapPacks.erase(i)

# ---------- turned any way, and partly in the ground
func mouse_at(p: Vector2, down := -1) -> void:      # p in dots of the screen; down: 1 press, 0 let go
	var q := get_viewport().get_screen_transform() * p; var m := InputEventMouseMotion.new(); m.position = q; m.global_position = q; m.relative = Vector2(5, 0); Input.parse_input_event(m); await frames(2)
	if down >= 0: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down == 1; e.position = q; e.global_position = q; Input.parse_input_event(e); await frames(2)
func hold_key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; e.ctrl_pressed = down and k == KEY_CTRL; Input.parse_input_event(e); await frames(1)
## The mesh of a thing as it is drawn, hit by a line straight down. NAN when it misses.
func seen_at(mesh: Mesh, at: Transform3D, x: float, z: float) -> float:
	var inv := at.affine_inverse(); var a := inv * Vector3(x, at.origin.y + 20.0, z); var hit: Dictionary = mesh.generate_triangle_mesh().intersect_ray(a, (inv.basis * Vector3.DOWN).normalized()); return (at * (hit.position as Vector3)).y if not hit.is_empty() else NAN
func solid_at(x: float, z: float, y: float) -> float:
	var r: Dictionary = main.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 20.0, z), Vector3(x, y - 20.0, z), 1 | SoftTires.OUTER)); return r.position.y if r else NAN
## How far what you see and what is solid are apart on the top of a thing, metres.
func mismatch(k: int) -> float:
	var L := ed.layer; var o: Dictionary = L.things[k]; var at := L.place_of(o); var mesh: Mesh; var worst := 0.0; var n := 0
	if o.k == "rock": mesh = RockModel.shape(MapPacks.shapes()[o.t]).mesh; at = at * Transform3D(Basis.from_scale(Vector3(o.s[0], o.s[1], o.s[2])), Vector3.ZERO)
	elif o.k == "log": mesh = LogModel.build(MapLayer.log_of(o).merged({"stubs": 0}, true), "mesh").mesh
	else: mesh = main.obstacles.tires._shapes[o.t][2] if MapPacks.types().tires.has(o.t) else main.obstacles.log_parts(o.t, absi(main.obstacles.logs.keys()[-1]) % 3).mesh
	for a in 5: for b in 5:
		var far := 0.27 if MapPacks.types().tires.has(o.get("t", "")) else 0.09; var x := at.origin.x + (a - 2) * far; var z := at.origin.z + (b - 2) * far; var s := seen_at(mesh, at, x, z)
		if is_nan(s) or s < L.top(x, z) + 0.03: continue
		if [[0.06, 0.0], [-0.06, 0.0], [0.0, 0.06], [0.0, -0.06]].any(func(d): var q := seen_at(mesh, at, x + d[0], z + d[1]); return is_nan(q) or absf(q - s) > 0.12): continue      # not at the very rim: rubber is rounder than its solid pieces
		n += 1; worst = maxf(worst, absf(s - solid_at(x, z, s)))
	return worst if n > 1 else 99.0
## Signs that look like trail signs, with words of the player's own.
func typed() -> void:
	await edit(MapPacks.fresh("Signs")); var L := ed.layer; var at := ground(34, -58); L.set_bare([[34.0, -58.0, 20.0]]); L.finish(); main.using_pad = true; ed.use("sign"); await frames(2)
	var find_row := func(nm: String) -> Dictionary: var l: Array = ed.ui.rows.filter(func(r): return r.name == nm); return l[0] if l.size() > 0 else {}
	var type := func(t: String) -> void: var e: LineEdit = find_row.call("Text (type anything)").value; e.text = t; e.text_changed.emit(t)
	var shown := func(k: int) -> Array: return L._nodes[k].find_children("*", "Label3D", true, false).map(func(l): return l.text.replace("\n", " "))
	var arrows := func(k: int) -> int: return L._nodes[k].find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh == PlankSign._arrow).size()
	ok("the Sign tool starts with a trail sign", ed.opt.planked and ed.opt.planks.size() == 1); type.call("Uncle Bob's Mud Hole"); find_row.call("Arrow").set.call("both"); ed.look_from(at + Vector3(0, 3, 7), at); await aim_at(at); await tap(JOY_BUTTON_A); L.finish(); var k: int = L.things.keys()[-1]
	ok("typed words stand on it, on both sides", shown.call(k) == ["Uncle Bob's Mud Hole", "Uncle Bob's Mud Hole"], str(shown.call(k))); ok("both ways: two arrows on each side", arrows.call(k) == 4, "%d" % arrows.call(k)); var face: Vector3 = L.place_of(L.things[k]).basis.z; ok("it looks at you when you put it down", face.dot(((ed.eye - L.place_of(L.things[k]).origin) * Vector3(1, 0, 1)).normalized()) > 0.9, "%.2f" % face.dot(((ed.eye - L.place_of(L.things[k]).origin) * Vector3(1, 0, 1)).normalized()))
	for q in [["", 0, 0], ["left", 1, 0], ["right", 0, 1], ["both", 1, 1], ["ahead", 1, 0]]: var p := PlankSign.plan({"arrow": q[0]}, 1.0, false); var b := PlankSign.plan({"arrow": q[0]}, -1.0, false); ok("arrow \"%s\" is where it should be, and points the same way from behind" % q[0], int(p.has("left")) == q[1] and int(p.has("right")) == q[2] and (q[0] == "ahead" or int(b.has("right")) == q[1] and int(b.has("left")) == q[2]))
	# more planks, a tag, and changing one that stands
	ed.use("pick"); ed.sel = [k]; ed.pose.chosen(); ed.ui.build(); find_row.call("Add a plank").set.call(); await frames(3); ok("a second plank, and the panel shows it", L.things[k].planks.size() == 2 and ed.opt.plank == 1 and not find_row.call("Plank").is_empty()); find_row.call("Arrow").set.call("left"); find_row.call("Trail tag").set.call("Tailbone"); L.finish(); await frames(2)
	ok("a tag brings the name of its trail", L.things[k].planks[1] == {"text": "Tailbone", "arrow": "left", "tag": "Tailbone"} and L.things[k].planks[0].arrow == "both", str(L.things[k].planks)); type.call("Turn here"); L.finish(); ok("and it can be typed over", "Turn here" in shown.call(k), str(shown.call(k)))
	var st := ed.undo.size(); type.call("Turn here now"); ok("typing on is one undo step", ed.undo.size() == st); ed.step(true); L.finish(); ok("undo takes it back", L.things[k].planks[1].text != "Turn here now", str(L.things[k].planks[1])); ed.step(false); L.finish()
	for n in 2: find_row.call("Add a plank").set.call(); await frames(3)
	ok("at most four planks", L.things[k].planks.size() == 4 and find_row.call("Add a plank").is_empty()); find_row.call("Remove plank").set.call(); await frames(3); ok("one can be taken away", L.things[k].planks.size() == 3); type.call("<x>[b]" + "W".repeat(90)); L.finish(); ok("very long words are cut and still fit", L.things[k].planks[ed.opt.plank].text.length() <= PlankSign.LETTERS)
	for t in ["Hi", "Uncle Bob's Mud Hole", "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", "Big rocks ahead, keep left and go slow"]: var w := PlankSign.words(t, 1.7); var f := ThemeDB.fallback_font; var wide := 0.0; for l in w[0].split("\n"): wide = maxf(wide, f.get_string_size(l, 0, -1, 64).x * w[1]); ok("\"%s\" stays on its plank" % t.left(20), wide <= 1.71 and w[0].split("\n").size() * 78 * w[1] < 0.5, "%.2f m wide" % wide)
	# files
	var p := L.pack(ed.info); var again := MapPacks.parse(MapPacks.to_files(p)); ok("kept in the pack", again.wrong == "" and words(again.pack) == words(p) and again.pack.things.any(func(o): return o.has("planks") and o.planks.size() == 3), again.wrong); ok("older games refuse it instead of showing it wrong", MapPacks.format_of(p) == 3)
	for bad in [["no planks", []], ["not a list", "x"], ["five planks", range(5).map(func(_i): return PlankSign.fresh())], ["an arrow that is not there", [{"text": "a", "arrow": "up"}]], ["a number for words", [{"text": 5, "arrow": ""}]], ["a list for a tag", [{"text": "a", "arrow": "", "tag": []}]]]:
		var f := MapPacks.to_files(p); var j = JSON.parse_string(f["things.json"].get_string_from_utf8()); for o in j.things: if o.has("planks"): o.planks = bad[1]
		f["things.json"] = JSON.stringify(j).to_utf8_buffer(); var got := MapPacks.parse(f); ok("refused: " + bad[0], got.wrong != "", got.wrong)
	# the map's own trail signs can go, and can be moved
	ed.sel = []; var e: Array = own_near("board", Vector3(30, 0, -58), 2500.0).filter(func(q): return L.own.thing(q).has("planks")); ok("the boards of the side trails can be chosen", e.size() == W_PATHS() * 2, "%d" % e.size()); var n0 := L.things.size(); ed.sel = [ed.lend(e[0])]; ed._each("x", func(q): q.at[0] += 1.0); L.finish(); ok("moved: it becomes one of ours", L.things.size() == n0 + 1 and L.gone.size() == 1 and not L.own.there(e[0])); ed.step(true); L.finish(); ed.sel = [ed.lend(e[0])]; ed.remove(); L.finish(); ok("deleted", L.gone.size() == 1 and not L.own.there(e[0])); ed.leave()
func W_PATHS() -> int: return main.world.data.paths.size()
func typed_pictures(snap: Callable) -> void:
	await edit(MapPacks.fresh("Signs")); var L := ed.layer; var at := ground(34, -58); L.set_bare([[34.0, -58.0, 22.0]]); L.finish(); main.using_pad = false; ed.use("sign"); ed.look_from(at + Vector3(0, 2.6, 7.5), at + Vector3(0, 1.5, 0)); var x := -3.6
	for P in [[{"text": "Uncle Bob's Mud Hole", "arrow": "both", "tag": ""}], [{"text": "Tailbone", "arrow": "left", "tag": "Tailbone"}, {"text": "Camp", "arrow": "right", "tag": ""}, {"text": "Boulder Alley", "arrow": "both", "tag": "Boulder Alley"}, {"text": "Big rocks ahead, keep left and go slow", "arrow": "ahead", "tag": ""}], [{"text": "Dead end", "arrow": "", "tag": ""}]]: ed.opt.planks = P; ed.aim.pos = ground(at.x + x, at.z); ed.aim.ok = true; ed._put_one(); x += 3.6
	L.finish(); ed.use("pick"); ed.opt.plank = 0; ed.sel = [L.things.keys()[1]]; ed.pose.chosen(); ed.ui.build(); await frames(12); await snap.call("signs_chosen"); ed.sel = []; ed.ui.build(); ed.look_from(at + Vector3(0, 2.6, -7.5), at + Vector3(0, 1.5, 0)); await frames(6); await snap.call("signs_back"); ed.look_from(at + Vector3(1, 3.2, 26), at + Vector3(0, 1.5, 0)); await frames(6); await snap.call("signs_far")
func poses() -> void:
	var W: World = main.world; ok("a pack from before is read as it was", words(MapPacks.read("res://maps/penny_loop").pack) == "6e98f15d61d9e497", words(MapPacks.read("res://maps/penny_loop").pack)); await edit(MapPacks.fresh("Poses")); var L := ed.layer; var P := ed.pose; var c := ground(30, -58); L.set_bare([[30.0, -58.0, 30.0]]); L.finish(); main.using_pad = true
	# ---- every kind, turned three ways and sunk while it is put down
	var made := {}; var i := 0
	for how in [["rock", {"shape": "block_a", "size": 1.2}], ["log", {"fixed": true, "length": 4.0, "thick": 0.3}], ["log", {"fixed": false, "log": "mid"}], ["tire", {"soft": true, "tire": "tractor", "flat": true}], ["tire", {"soft": false, "tire": "tractor", "flat": false}], ["sign", {"text": "Turned"}]]:
		ed.use(how[0]); ed.opt.merge(how[1], true); ed.opt.wild = 0 if how[0] == "rock" else 1; ed.opt.turn = 40.0; ed.opt.tip = 25.0; ed.opt.roll = -30.0; ed.opt.under[how[0]] = 0.3; await aim_at(ground(c.x - 15 + i * 6, c.z + 2)); await tap(JOY_BUTTON_A); var k: int = L.things.keys()[-1]; var o: Dictionary = L.things[k]; made[k] = o
		var b := MapPose.basis_of(o); var s := P.share(o); var deep := 0.3 if o.k != "loose" else 0.0; ok("%s: put down turned around X, Y and Z, and as deep as asked" % o.k, absf(b.y.y) < 0.95 and absf(s - deep) < 0.02, "%s, up %.2f" % [P.words(o), b.y.y]); if o.k != "sign": await wait(2); L.finish(); var m := mismatch(k); ok("%s: what is solid is what you see" % o.k, m < 0.09, "%.3f m apart" % m)
		i += 1
	var h := words(L.pack(ed.info)); var again := MapPacks.parse(MapPacks.to_files(L.pack(ed.info))); ok("all of it is kept in the pack", again.wrong == "" and words(again.pack) == h and again.pack.things.size() == 6)
	# ---- rings and the arrow, with the mouse
	ed.use("pick"); var rk: int = made.keys()[0]; ed.sel = [rk]; P.chosen(); ed.ui.build(); var o0: Dictionary = L.things[rk].duplicate(true); var here := L.place_of(o0).origin; ed.look_from(here + Vector3(2.5, 3.0, 4.5), here); main.using_pad = false; await frames(3); var cam: Camera3D = main.cam; var steps := ed.undo.size()
	for axis in 3:
		var was: Dictionary = L.things[rk].duplicate(true); var mid := P.middle(); var ring := P.ring(axis, mid, P.radius(mid)); var at := -1
		for q in 40: var f := P.find(cam.unproject_position(ring[q])); if f.get("part", -1) == axis and P.find(cam.unproject_position(ring[q + 6])).get("part", -1) == axis: at = q; break
		await mouse_at(cam.unproject_position(ring[at]), 1)
		for q in range(1, 7): await mouse_at(cam.unproject_position(ring[at + q]))
		await mouse_at(cam.unproject_position(ring[at + 6]), 0); var by := MapPose.basis_of(was).inverse() * MapPose.basis_of(L.things[rk]); var turned := rad_to_deg(by.get_rotation_quaternion().get_angle()); var along := (MapPose.basis_of(L.things[rk]) * MapPose.basis_of(was).inverse()).get_rotation_quaternion().get_axis()
		ok("the %s ring turns it around %s" % [["red", "green", "blue"][axis], P.NAMES[axis]], absf(turned - 45.0) < 5.0 and absf(along.dot(P.AXES[axis])) > 0.99, "%.0f degrees" % turned)
	ok("each drag is one step", ed.undo.size() == steps + 3, "%d" % (ed.undo.size() - steps))
	for q in 3: ed.step(true)
	ok("and undo brings it back", L.things[rk] == o0); ed.redo.clear(); ed.sel = [rk]; P.chosen(); await hold_key(KEY_CTRL, true); var mid := P.middle(); var ring := P.ring(1, mid, P.radius(mid)); var at := 0
	for q in 40: if P.find(cam.unproject_position(ring[q])).get("part", -1) == 1 and P.find(cam.unproject_position(ring[q + 5])).get("part", -1) == 1: at = q; break
	await mouse_at(cam.unproject_position(ring[at]), 1)
	for q in range(1, 6): await mouse_at(cam.unproject_position(ring[at + q]))
	await mouse_at(cam.unproject_position(ring[at + 5]), 0); await hold_key(KEY_CTRL, false); var t := rad_to_deg((MapPose.basis_of(L.things[rk]) * MapPose.basis_of(o0).inverse()).get_rotation_quaternion().get_angle()); ok("with Ctrl it goes in steps of 15 degrees", absf(t - snappedf(t, 15.0)) < 0.1 and t > 20.0, "%.1f" % t)
	mid = P.middle(); var tipp: Vector3 = P.arrow(mid, P.radius(mid))[1]; var s0 := P.gaps(L.things[rk]).x; await mouse_at(cam.unproject_position(tipp - Vector3.UP * 0.05), 1); await mouse_at(cam.unproject_position(tipp + Vector3.UP * 0.35)); await mouse_at(cam.unproject_position(tipp + Vector3.UP * 0.45), 0); ok("the arrow lifts it", absf(P.gaps(L.things[rk]).x - s0 - 0.5) < 0.08, "%.2f m" % (P.gaps(L.things[rk]).x - s0))
	for k in made: ed.sel = [k]; ed.raise(-9.0); var o: Dictionary = L.things[k]; ok("%s: never all the way under" % o.k, P.share(o) <= (0.56 if o.k == "sign" else 0.96) and (o.k != "loose" or P.gaps(o).x > -0.06), P.words(o))
	ok("the checker sees what hardly shows", MapCheck.look(ed).any(func(a): return "hardly show" in a.text))
	# ---- sliders, buttons, several at once, controller
	ed.sel = [rk]; P.home = {rk: o0}; P.put_angle(2, 100.0); P.put_angle(0, 120.0); ok("sliders set each angle by itself", P.angles(rk).x == 120.0 and P.angles(rk).z == 100.0, str(P.angles(rk))); ed.level(); ok("Level makes it straight", MapPose.basis_of(L.things[rk]).y.y > 0.9999); ed.drop(); ok("Drop puts it on the ground", absf(P.share(L.things[rk]) - 0.05) < 0.01); ed.random_turn(); var r1: Array = L.things[rk].q; ed.random_turn(); ok("Random is another way each time", L.things[rk].q != r1 and P.share(L.things[rk]) > 0.1); P.put_back(); ok("Put it back does", L.things[rk] == o0)
	ed.sel = made.keys(); P.chosen(); ed.ui.build(); steps = ed.undo.size(); var each := made.keys().map(func(k): return P.angles(k)); ed.slid(true); P.put_angle(0, P.angles(rk).x + 10.0); await wait(200); P.put_angle(0, P.angles(rk).x + 10.0); ed.slid(false); ok("several at once, each in its place, one step for one pull", ed.undo.size() == steps + 1 and range(6).all(func(q): return absf(angle_difference(deg_to_rad(P.angles(made.keys()[q]).x), deg_to_rad(each[q].x + 20.0))) < 0.02)); P.put_angle(0, 5.0); ok("the next pull is another step", ed.undo.size() == steps + 2)
	main.using_pad = true; ed.sel = [rk]; ed.ui.build(); var names := ed.ui.rows.map(func(r): return r.name); var ok_pad := true
	for nm in ["In the ground", "Turn, Y", "Tip, X", "Roll, Z"]: ed.ui.row = names.find(nm); var was: Dictionary = L.things[rk].duplicate(true); await tap(JOY_BUTTON_DPAD_RIGHT); ok_pad = ok_pad and L.things[rk] != was
	ok("the controller changes all four", ok_pad)
	# ---- grass
	ed.cancel(); var gi := -1
	for q in range(0, L._grass0.size(), 4): if Vector2(L._grass0[q] - c.x, L._grass0[q + 2] - c.z - 14.0).length() < 14.0 and W.grass[q] < 5000.0: gi = q; break
	var g := Vector2(L._grass0[gi], L._grass0[gi + 2]); var gk := ed.number(); ed.change("x", {gk: ed.tidy({"k": "rock", "t": "boulder_a", "at": [g.x, 0.1, g.y], "q": MapEditor.quat(MapPose.from_angles(Vector3(50, 20, 70))), "s": [0.8, 0.8, 0.8]})}); L.finish(); ok("no grass grows through a rock", W.grass[gi] > 5000.0); ed.step(true); L.finish(); ok("and it is back when the rock is gone", W.grass[gi] < 5000.0)
	# ---- a wheel on a sunk rock and on a tilted one
	for how in [["sunk", 0.45, Vector3.ZERO], ["tilted", 0.35, Vector3(12, 30, 9)]]:
		for k in L.things.keys(): L.put(k, null)
		var o := {"k": "rock", "t": "block_a", "at": [c.x, 0.0, c.z], "q": MapEditor.quat(MapPose.from_angles(how[2])), "s": [3.4, 1.0, 3.4]}; P.put_share(o, how[1]); L.put(1, ed.tidy(o)); L.finish(); ed.opt.built = false; ed.look_from(c + Vector3(0, 9, 1), c); ed.drive(); var tr: Truck = main.truck; tr.place(ground(c.x, c.z) + Vector3.UP * 2.2, 0.4); tr.handbrake = true; await wait(400)
		var pl := L.place_of(o) * Transform3D(Basis.from_scale(Vector3(3.4, 1.0, 3.4)), Vector3.ZERO); var mesh: Mesh = RockModel.all()[MapPacks.shapes().block_a].mesh; var worst := 0.0; var on := 0
		for w in tr.wheels: if w.grounded and w.kind == "rock": on += 1; var s := seen_at(mesh, pl, w.hit.x, w.hit.z); worst = maxf(worst, maxf(absf(s - w.hit.y), absf((w.node.global_position - w.hit).length() - tr.radius)))
		ok("wheels rest on a %s rock where you see it" % how[0], on >= 2 and worst < 0.07, "%d wheels, off by %.3f m at most" % [on, worst]); tr.handbrake = false; ed.stop_drive()
	# ---- a loose log starts as it was turned, and does not jump when it is touched
	for k in L.things.keys(): L.put(k, null)
	ed.use("log"); ed.opt.fixed = false; ed.opt.log = "mid"; ed.opt.turn = 20.0; ed.opt.tip = 35.0; ed.opt.roll = 10.0; await aim_at(c); await tap(JOY_BUTTON_A); var lg: DownedLog = main.obstacles.logs[main.obstacles.logs.keys().max()]; var p0 := lg.global_position; ok("a loose log starts turned", absf(lg.global_basis.z.y) > 0.4, "%.2f" % lg.global_basis.z.y); lg.wake(1); var top_speed := 0.0
	for q in 200: await get_tree().physics_frame; top_speed = maxf(top_speed, lg.linear_velocity.length())
	ok("it falls, it does not fly", top_speed < 5.0 and lg.global_position.distance_to(p0) < 3.0 and absf(lg.global_basis.z.y) < 0.35, "%.1f m/s, %.1f m" % [top_speed, lg.global_position.distance_to(p0)])
	# ---- stamp any way up
	ed.use("stamp"); ed.opt.stamp = "rocks"; ed.opt.stamp_wild = true; await aim_at(ground(c.x + 5, c.z)); await tap(JOY_BUTTON_A); var rocks := L.things.values().filter(func(o): return o.k == "rock"); ok("a stamp of rocks any way up, all partly in the ground", rocks.size() > 10 and rocks.all(func(o): var s := P.share(o); return s > 0.07 and s < 0.96) and rocks.any(func(o): return MapPose.basis_of(o).y.y < 0.0), "%d" % rocks.size()); ed.opt.stamp_wild = false
	ed.undo.clear(); ed.saved_at = 0; ed.leave(); await wait(3)

# ---------- deleting and moving what belongs to the map
## Entries of one kind near a place, the nearest first.
func own_near(kind: String, c: Vector3, r: float) -> Array:
	var out := []; var L := ed.layer
	for x in range(floori((c.x - r) / 64.0), floori((c.x + r) / 64.0) + 1): for z in range(floori((c.z - r) / 64.0), floori((c.z + r) / 64.0) + 1): for e in L.own.here(Vector2i(x, z)): if e.id[0] == kind and L.own.there(e) and Vector2(e.id[2] - c.x, e.id[3] - c.z).length() < r: out.append(e)
	out.sort_custom(func(a, b): return Vector2(a.id[2] - c.x, a.id[3] - c.z).length() < Vector2(b.id[2] - c.x, b.id[3] - c.z).length()); return out
## Look at a thing of the map from a side where it is the first one in the way.
func see(e: Dictionary) -> bool:
	main.using_pad = true
	var o := ed.layer.own.thing(e); var p: Vector3 = ed.layer.place_of(o).origin + Vector3.UP * ({"tree": 1.2, "sign": 1.8, "board": 1.5}.get(o.k, 0.0))
	for back in [Vector3(0, 3, 4), Vector3(4, 3, 0), Vector3(0, 3, -4), Vector3(-4, 3, 0), Vector3(0.1, 8, 0.2), Vector3(2, 1.2, 2), Vector3(-2, 1.2, -2)]:
		await aim_at(p, back); ed._aim(true)
		if ed.aim.has("own") and ed.aim.own.key == e.key: return true
	return false
func hit_what(e: Dictionary):
	var o := ed.layer.own.thing(e); var p := ed.layer.place_of(o).origin; var r: Dictionary = main.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(3, 0.9, 0) if o.k == "tree" else p + Vector3.UP * 6, p + Vector3.UP * 0.9 if o.k == "tree" else p, 0xffffffff)); return [r.collider.get_instance_id(), snappedf(r.position.y, 0.02), snappedf(r.position.x, 0.02)] if r else null
func gone() -> void:
	var W: World = main.world; var o: Obstacles = main.obstacles; var start: Dictionary = print_of(true); ok("a pack from before is read as it was", words(MapPacks.read("res://maps/penny_loop").pack) == "6e98f15d61d9e497"); await edit(MapPacks.fresh("Tidy")); var L := ed.layer; L.finish(); ed.use("pick"); main.using_pad = true
	var same: Dictionary = print_of(true); var total := {}; var twins := {}; var seen := {}
	for x in range(-18, 18): for z in range(-18, 18):
		for e in L.own.here(Vector2i(x, z)):
			total[e.id[0]] = total.get(e.id[0], 0) + 1
			if seen.has(e.key): twins[e.key] = true
			seen[e.key] = true
	ok("every thing of the map has its own name", total.size() == 8 and twins.is_empty() and total.log == o.data.fixed.size() and total.tire == o.data.tires.size() and total.loose == o.data.loose.size(), "%s, twice: %s" % [total, twins.keys().slice(0, 5)]); ok("each playground sign, trail sign and ford marker is known", L.own._boards.size() == o.places.filter(func(p): return p.has("sign")).size() + W.data.paths.size() * 2 + W.data.fords.size(), str(L.own._boards.map(func(b): return b[1])))
	# ---- each kind: choose, delete, undo, redo
	var pit := Vector3(o.data.loose[0][1], 0, o.data.loose[0][3]); var took := {}
	for kind in ["rock", "stone", "log", "tire", "loose", "spot", "tree", "board"]:
		var e := {}; var c := pit if kind in ["tire", "loose"] else Vector3(30, 0, -58)
		for q in own_near(kind, c, 900.0 if kind in ["spot", "board"] else 160.0).slice(0, 25): if await see(q): e = q; break
		ok("%s: can be pointed at" % kind, not e.is_empty())
		if e.is_empty(): continue
		same = print_of(true); var g0n := L.gone.size(); ed.ui.queue_redraw(); await frames(2); var was = hit_what(e); await tap(JOY_BUTTON_A); ok("%s: chosen, and nothing changed yet" % kind, ed.sel.size() == 1 and ed.loan.has(ed.sel[0]) and L.gone.size() == g0n and L.things.is_empty(), MapOwn.words(e.id)); var n := ed.undo.size()
		await key(KEY_DELETE); L.finish(); await wait(3); var now = hit_what(e); ok("%s: deleted" % kind, L.gone.has(e.key) and not L.own.there(e) and L.things.is_empty() and ed.undo.size() == n + 1)
		if kind == "loose": ok("loose: the tire is out of the world", not o.logs.has(Obstacles.LOOSE + int(e.n)))
		elif not kind in ["board", "stone"]: ok("%s: nothing to bump into any more" % kind, was != null and now != was, "%s, then %s" % [was, now])
		ed.step(true); L.finish(); await wait(3); var d := differ(same, print_of(true)); ok("%s: undo brings it back, exactly" % kind, (d in ["", "logs"] or kind in ["spot", "loose"] and not "rocks" in d and not "seen" in d) and L.own.there(e), d); ed.step(false); L.finish(); ok("%s: redo" % kind, not L.own.there(e)); took[kind] = e
	ok("eight kinds, eight deleted", L.gone.size() == 8, "%d" % L.gone.size())
	# ---- the rock is not solid any more, and a wheel goes to the ground
	var big_: Array = own_near("rock", Vector3(30, 0, -58), 400.0).filter(func(e): return o.rock_cells[e.c][e.n][9] > 0.35 and e.r < 2.0 and o.rock_cells[e.c][e.n][9] < 0.9); var bump := {}
	for e in big_: if L._splat_tex != null and own_near("tree", Vector3(e.id[2], 0, e.id[3]), 5.0).is_empty() and own_near("log", Vector3(e.id[2], 0, e.id[3]), 6.0).is_empty() and own_near("rock", Vector3(e.id[2], 0, e.id[3]), 3.0).size() == 1: bump = e; break
	ok("a lone rock to drive on", not bump.is_empty())
	if not bump.is_empty():
		var at := Vector3(bump.id[2], 0, bump.id[3]); var s0 := solid_at(at.x, at.z, L.top(at.x, at.z)); var g0 := L.top(at.x, at.z); ed.change("x", {ed.lend(bump): null}); L.finish(); await wait(3); var s1 := solid_at(at.x, at.z, g0); ok("only the ground is solid where the rock was", s0 > g0 + 0.15 and absf(s1 - g0) < 0.06, "%.2f m, then %.2f m" % [s0 - g0, s1 - g0])
		ed.look_from(at + Vector3(0, g0 + 9, 1), Vector3(at.x, g0, at.z)); ed.opt.built = false; ed.drive(); var tr: Truck = main.truck; tr.place(Vector3(at.x, g0 + 1.6, at.z), 0.4); tr.handbrake = true; await wait(300); ok("no wheel finds it in a test drive", tr.wheels.all(func(w): return w.grounded) and tr.wheels.all(func(w): return not w.grounded or Vector2(w.hit.x - at.x, w.hit.z - at.z).length() > bump.r or w.kind != "rock"), str(tr.wheels.map(func(w): return w.kind))); tr.handbrake = false; ed.stop_drive()
	# ---- save, read, play
	var P := L.pack(ed.info); var back := MapPacks.parse(MapPacks.to_files(P)); ok("kept in the pack", back.wrong == "" and back.pack.gone == P.gone and words(back.pack) == words(P), back.wrong); var fj = JSON.parse_string(MapPacks.to_files(P)["pack.json"].get_string_from_utf8()); ok("only such a pack asks for the newer game", int(fj.format) == 2 and MapPacks.format_of(MapPacks.read("res://maps/penny_loop").pack) == 1 and not "gone" in MapPacks.things_text(MapPacks.fresh("x")))
	var full: Dictionary = print_of(true); ed.save(); var id: String = ed.info.id; ed.leave(); await wait(3); var d2 := differ(start, print_of(true)); ok("leaving puts the map back", d2 in ["", "logs"], d2); MapPacks.set_on(id, true); main.packs.play(); var d3 := differ(full, print_of(true)); ok("switched on, the game has the same map", d3 in ["", "logs"], d3); ok("no loose log comes back in a new round", not o.logs.has(took.spot.n + 1)); o.scatter_logs(o.round_ + 1); ok("not in the next one either", not o.logs.has(took.spot.n + 1) and not o.logs.has(Obstacles.LOOSE + int(took.loose.n)) if took.has("spot") and took.has("loose") else false); MapPacks.set_on(id, false); main.packs.play(); o.scatter_logs(1); d2 = differ(start, print_of(true)); ok("switched off, it is the map again", d2 in ["", "logs"], d2)
	# ---- the map was built again: moved a little, or not there
	P = MapPacks.read(MapPacks.dir_of(id)).pack; var Q := P.duplicate(true); Q.id = "zz_moved"; var g: Array = took.log.id.duplicate(); Q.gone = [[g[0], g[1], g[2] + 0.2, g[3] - 0.1], ["rock", took.rock.id[1], 1000.0, 1000.0]]; MapPacks.write(Q); MapPacks.set_on("zz_moved", true); main.packs.play(); ok("moved 20 cm by a new map: still the right one", main.packs.own.hid.log.has(took.log.n) and main.packs.own.lost.size() == 1); MapPacks.set_on("zz_moved", false); main.packs.play(); main.menu.show_maps(); await frames(2)
	await edit(MapPacks.read("user://maps/zz_moved").pack); L = ed.layer; L.finish(); ok("the checker says what was not found", MapCheck.look(ed).any(func(a): return "not on the map any more" in a.text)); ed.leave(); MapPacks.erase("zz_moved")
	# ---- two packs, combine, others
	var A := MapPacks.fresh("One"); A.id = "aa_one"; A.gone = [took.rock.id, took.log.id]; var B := MapPacks.fresh("Two"); B.id = "bb_two"; B.gone = [took.log.id, took.tree.id]; ok("test packs", MapPacks.write(A) == "" and MapPacks.write(B) == ""); MapPacks.set_on("aa_one", true); MapPacks.set_on("bb_two", true); main.packs.play(); var both: Dictionary = print_of(true); ok("two packs: gone in either is gone", main.packs.own.hid.log.size() == 1 and main.packs.own.hid.tree.size() == 1 and main.packs.own.hid.rocks.size() == 1); MapPacks.set_on("bb_two", false); main.packs.play(); ok("one of them off: only its own comes back", main.packs.own.hid.log.size() == 1 and main.packs.own.hid.tree.is_empty())
	var T := PackCombine.in_order([MapPacks.read("user://maps/aa_one").pack, MapPacks.read("user://maps/bb_two").pack]); var sp := PackCombine.look(T); var kp := []; kp.resize(sp.size()); kp.fill(PackCombine.BOTH); var C: Dictionary = PackCombine.make(T, sp, kp); C.pack.id = "cc_all"; ok("combined: all three, none twice", C.wrong.is_empty() and C.pack.gone.size() == 3, str(C.pack.gone)); MapPacks.write(C.pack); MapPacks.set_on("aa_one", false); MapPacks.set_on("cc_all", true); main.packs.play(); d2 = differ(both, print_of(true)); ok("and it is the same world as both", d2 in ["", "logs"], d2); MapPacks.set_on("cc_all", false); main.packs.play()
	await edit(MapPacks.read("user://maps/aa_one").pack); L = ed.layer; ed.show_others(["bb_two"]); L.finish(); ok("shown packs of others: theirs is gone too, but not ours to save", not L.own.there(took.tree) and L.pack(ed.info).gone.size() == 2); ed.show_others([]); L.finish(); ok("hidden again it is back", L.own.there(took.tree) and not L.own.there(took.log)); ed.leave(); for i in ["aa_one", "bb_two", "cc_all"]: MapPacks.erase(i)
	# ---- moving, turning, sinking, copying: a changed copy
	await edit(MapPacks.fresh("Moved")); L = ed.layer; L.finish(); ed.use("pick"); main.using_pad = true; same = print_of(true)
	for kind in ["rock", "log", "tire", "loose", "tree"]:
		var e: Dictionary = took[kind]; await see(e); await tap(JOY_BUTTON_A); var n := ed.undo.size(); var o0: Dictionary = ed.loan[ed.sel[0]].o.duplicate(true) if ed.sel.size() == 1 and ed.loan.has(ed.sel[0]) else {}; ok("%s: chosen" % kind, not o0.is_empty())
		if o0.is_empty(): ed.cancel(); continue
		ed.pose.put_angle(1, ed.pose.angles(ed.sel[0]).y + 40.0); L.finish(); await wait(2); var k: int = ed.sel[0]; ok("%s: turned. The old one is gone, the new one is ours" % kind, L.things.has(k) and L.gone.has(e.key) and not L.own.there(e) and ed.undo.size() == n + 1 and L.things[k].q != o0.q and L.things[k].at[0] == o0.at[0])
		ed.step(true); L.finish(); var d := differ(same, print_of(true)); ok("%s: one undo puts both back" % kind, L.things.is_empty() and L.gone.is_empty() and d in ["", "logs"], d); ed.step(false); L.finish(); var pk := MapPacks.parse(MapPacks.to_files(L.pack(ed.info))); ok("%s: the copy can be saved and read" % kind, pk.wrong == "" and pk.pack.things.size() == 1 and words(pk.pack) == words(L.pack(ed.info)), pk.wrong)
		if kind == "loose": var was0: Transform3D = Transform3D.IDENTITY; ed.step(true); L.finish(); was0 = o.logs[Obstacles.LOOSE + int(e.n)].home; var o1 := L.own.thing(e); o1.at[1] += 0.002; ed.change("x", {ed.lend(e): o1}); L.finish(); await wait(2); var near := o.logs.values().filter(func(l): return l.home.origin.distance_to(was0.origin) < 0.02); ok("loose: the copy lies just as the old one", near.size() == 1 and near[0].home.basis.is_equal_approx(was0.basis) or near.size() == 1 and near[0].home.basis.get_rotation_quaternion().angle_to(was0.basis.get_rotation_quaternion()) < 0.01, str(near.size()))
		elif kind != "tree": var m := mismatch(k); ok("%s: the copy is solid where you see it" % kind, m < 0.12, "%.3f" % m)
		else: var tr0: Vector3 = L.place_of(L.things[k]).origin; var r: Dictionary = W.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(tr0 + Vector3(3, 1, 0), tr0 + Vector3(0, 1, 0), 1)); ok("tree: the trunk is solid, and a winch finds it", r and W.trees.size() == L._trees0.size() + 5)
		ed.step(true); L.finish(); ed.redo.clear(); ed.cancel()
	ok("the list of trees is as long as before", W.trees.size() == L._trees0.size()); var re: Dictionary = took.rock; await see(re); await tap(JOY_BUTTON_A); await key(KEY_D, true); L.finish(); ok("a copy leaves the map's own one alone", L.things.size() == 1 and L.gone.is_empty()); ed.step(true); ed.cancel()
	# a drag with the mouse
	var g2 := {"from": ground(re.id[2], re.id[3]), "was": {}}; var lk := ed.lend(re); ed.sel = [lk]; g2.was[lk] = ed.thing(lk); ed._drag = g2; L.dragging = true; ed.aim = {"ok": true, "pos": ground(re.id[2] + 2.0, re.id[3]), "ground": ground(re.id[2] + 2.0, re.id[3]), "thing": 0}; ed._do_drag(); ed._end_drag(); L.finish(); ok("dragged: one step, and undone in one", L.things.size() == 1 and L.gone.size() == 1 and absf(L.things[lk].at[0] - re.id[2] - 2.0) < 0.05); ed.step(true); L.finish(); ok("the drag is undone", L.things.is_empty() and L.gone.is_empty()); ed.cancel()
	# several with Shift+click, a mouse press this time
	var two_ := []
	for e in own_near("rock", Vector3(30, 0, -58), 250.0): if two_.size() < 2 and await see(e): two_.append(e); main.using_pad = false; await click(two_.size() > 1); main.using_pad = true
	ok("Shift+click chooses more", ed.sel.size() == 2 and ed.loan.size() == 2, "%d" % ed.sel.size()); var st := ed.undo.size(); await key(KEY_DELETE); L.finish(); ok("and Delete takes them all, in one step", L.gone.size() == 2 and ed.undo.size() == st + 1); ed.step(true); L.finish()
	main.using_pad = true; await see(took.board); await tap(JOY_BUTTON_A); st = ed.sel.size()
	if ed.loan[ed.sel[0]].o.k == "sign": ed._each("x", func(q): q.at[0] += 1.0); ok("a playground sign can be moved, it becomes one of ours", L.things.size() == 1 and L.gone.size() == 1); ed.step(true)
	ed.cancel(); var fm: Array = own_near("board", Vector3(30, 0, -58), 900.0).filter(func(e): return L.own.thing(e).k == "board"); ed.sel = [ed.lend(fm[0])]; ed.ui.build(); ed._each("x", func(q): q.at[0] += 1.0); ed.copy(); ok("ford markers can only be deleted, and it says so", L.things.is_empty() and L.gone.is_empty() and "Ford markers" in ed.ui._toast.text, ed.ui._toast.text); ed.remove(); L.finish(); ok("deleted", L.gone.size() == 1 and not L.own.there(fm[0])); ed.step(true); L.finish(); ed.redo.clear(); ed.undo.clear(); ed.cancel()
	# ---- the delete brush
	main.using_pad = true
	var tp := Vector3(took.tire.id[2], 0, took.tire.id[3]); ed.use("stamp"); ed.opt.stamp = "erase"; ed.opt.rub_size = 6.0; for q in ed.opt.rub: ed.opt.rub[q] = q == "tires"
	ed.ui.build(); ok("ticks for the kinds", ed.ui.rows.filter(func(r): return r.kind == "tick").size() == 7); var n0 := own_near("tire", tp, 6.0).size() + own_near("loose", tp, 6.0).size(); var r0 := own_near("rock", tp, 6.0).size() + own_near("stone", tp, 6.0).size() + own_near("tree", tp, 6.0).size(); await aim_at(ground(tp.x, tp.z), Vector3(0, 14, 9)); var hitp: Vector3 = ed.aim.get("ground", ed.aim.pos); await pad_key(JOY_BUTTON_A); await frames(5); await pad_key(JOY_BUTTON_A, false); L.finish()
	ok("the brush takes the tires and nothing else", n0 > 2 and own_near("tire", hitp, 5.5).is_empty() and own_near("loose", hitp, 5.5).is_empty() and L.gone.values().all(func(q): return q[0] in ["tire", "loose"]) and own_near("rock", tp, 6.0).size() + own_near("stone", tp, 6.0).size() + own_near("tree", tp, 6.0).size() == r0, "%d of %d" % [L.gone.size(), n0]); ok("one wipe is one step", ed.undo.size() == 1); var many := L.gone.size()
	# ---- bring back
	ed.look_from(ground(tp.x, tp.z) + Vector3(0, 9, 6), ground(tp.x, tp.z)); await key(KEY_U); main.using_pad = true; await frames(3); ok("red ghosts of all of them", ed.ghosts and ed._red.size() == many and ed.tool == "pick", "%d" % ed._red.size()); await tap(JOY_BUTTON_A); L.finish(); ok("a click brings one back", L.gone.size() == many - 1, "%d" % L.gone.size()); ed.step(true); L.finish(); ok("that can be undone", L.gone.size() == many); ed.bring_back(L.gone.keys()); L.finish(); await frames(3); d2 = differ(same, print_of(true)); ok("bring all back", L.gone.is_empty() and ed._red.is_empty() and d2 in ["", "logs"], d2); await key(KEY_U); main.using_pad = true; ok("U again hides them", not ed.ghosts)
	# ---- what has to stay
	var no_stops: bool = main.jobs.stops.is_empty(); if no_stops: main.jobs.stops["test"] = {"at": ground(60, 60)}      # objectives look for their places only outside the editor
	for what in [["the camp", ground(W.data.camp[0], W.data.camp[2] - 8.0)], ["a supply crate", W.crate_nodes[0].position], ["a trail start", main.starts[0]], ["a place jobs go to", main.jobs.stops.values()[0].at]]:
		var from: Vector3 = what[1] + Vector3(0, 7, 6); var dir: Vector3 = (what[1] + Vector3.UP * 0.6 - from).normalized(); var why := ed.why_not(from, dir, 9.5); ok("%s has to stay, and it says why" % what[0], why != "", why)
	if no_stops: main.jobs.stops.erase("test")
	# ---- how long it takes
	ed.use("pick"); var worst := 0; var t := 0; for e in [took.rock, took.tree, took.tire]: ed.look_from(ground(e.id[2], e.id[3]) + Vector3(0, 10, 30), ground(e.id[2], e.id[3])); await frames(2); t = Time.get_ticks_usec(); for q in 10: ed._aim(true); worst = maxi(worst, (Time.get_ticks_usec() - t) / 10)
	ok("pointing at things is quick", worst < 25000, "%.1f ms" % (worst / 1000.0)); ed.leave(); await wait(3); d2 = differ(start, print_of(true)); ok("at the end it is the plain map", d2 in ["", "logs"], d2); MapPacks.erase(id)
	# ---- files from strangers
	var good := MapPacks.to_files(P); for bad in [["not a list", "x"], ["a kind that is not there", [["truck", "a", 0, 0]]], ["too short", [["rock", "a", 0]]], ["a place outside", [["rock", "a", 0, 99999]]], ["text for a place", [["rock", "a", "0", 0]]], ["a long name", [["rock", "a".repeat(400), 0, 0]]], ["far too many", range(5000).map(func(q): return ["rock", "a", q * 0.1, 0])]]:
		var f := good.duplicate(); var j = JSON.parse_string(f["things.json"].get_string_from_utf8()); j.gone = bad[1]; f["things.json"] = JSON.stringify(j).to_utf8_buffer(); var got := MapPacks.parse(f); ok("refused, deleted things: " + bad[0], got.wrong != "", got.wrong)
	var tg := MapPacks.fresh("t"); tg.things = [{"k": "log", "t": "old", "at": [0.0, 0.0, 0.0], "q": [0.0, 0.0, 0.0, 1.0], "s": [0.2, 4.0], "seed": 5.0, "root": false, "x": {"bend": 0.05, "taper": 0.9, "moss": 0.3, "stubs": 2.0, "ends": ["cut", "broken"]}}]; ok("a log with its finer looks is fine", MapPacks.parse(MapPacks.to_files(tg)).wrong == "", MapPacks.parse(MapPacks.to_files(tg)).wrong)
	for bad in [["bend", 900.0], ["stubs", 5000.0], ["ends", ["cut", "res://x"]], ["notch", [5.0, -5.0, 0.2]], ["taper", "x"]]: var b := tg.duplicate(true); b.things[0].x[bad[0]] = bad[1]; var got := MapPacks.parse(MapPacks.to_files(b)); ok("refused, a log with a wrong " + bad[0], got.wrong != "", got.wrong)
func gone_pictures(snap: Callable, mouse: Callable) -> void:
	await edit(MapPacks.fresh("Tidy up")); main.using_pad = false; var L := ed.layer; L.finish(); var o: Obstacles = main.obstacles; ed.use("pick"); var p := Vector3(o.data.loose[0][1], 0, o.data.loose[0][3]); p = ground(p.x, p.z)
	var e := {}
	for q in own_near("rock", Vector3(30, 0, -58), 250.0): if o.rock_cells[q.c][q.n][9] > 0.5: e = q; break
	var at := ground(e.id[2], e.id[3]); ed.look_from(at + Vector3(2.6, 3.2, 5.6), at); await frames(3); await mouse.call(at + Vector3.UP * 0.2); await frames(6); await snap.call("gone_point"); ed.sel = [ed.lend(e)]; ed.pose.chosen(); ed.ui.build(); await frames(3); await snap.call("gone_chosen"); ed.cancel()
	ed.use("stamp"); ed.opt.stamp = "erase"; ed.opt.rub_size = 5.0; ed.ui.build(); ed.look_from(p + Vector3(3, 8, 13), p); await frames(3); await mouse.call(p); await frames(6); await snap.call("gone_brush"); ed._aim(true); ed.rub(); ed._end_rub(); L.finish(); await frames(3); ed.show_ghosts(true); await mouse.call(p + Vector3(8, 0, 3)); await frames(8); await snap.call("gone_ghosts"); ed.show_ghosts(false); await frames(4); await snap.call("gone_after")
	var tr := {}
	for q in own_near("tree", Vector3(30, 0, -58), 120.0): tr = q; break
	at = ground(tr.id[2], tr.id[3]); ed.use("pick"); ed.look_from(at + Vector3(5, 7, 17), at + Vector3.UP * 3); ed.sel = [ed.lend(tr)]; ed.pose.chosen(); ed._each("move", func(q): q.at[0] += 3.0); ed.pose.put_angle(0, 14.0); L.finish(); ed.show_ghosts(true); await frames(8); await snap.call("gone_tree")

# ---------- trees, buildings and props
func still_print() -> int:      # everything of ours that stands still, as it is drawn and as it is solid
	var out := []; var L: MapLayer = main.packs
	for c in L._still_nodes:
		for n in L._still_nodes[c]:
			if n is MultiMeshInstance3D: for q in n.multimesh.instance_count: out.append(str([c, n.multimesh.mesh.get_surface_count(), snapped(n.multimesh.mesh.get_aabb().size, Vector3.ONE * 0.01), snapped(n.multimesh.get_instance_transform(q).origin, Vector3.ONE * 0.01)]))
			else: for s in n.get_children(): out.append(str([c, s.shape.get_class(), snapped(s.position, Vector3.ONE * 0.01)]))
	return hash(_sorted(out))
func ray(a: Vector3, b: Vector3) -> Dictionary: return main.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
func inside(t: Dictionary, o: Dictionary) -> bool: var b := MapEditor.size_of(o); var l: Vector3 = main.packs.place_of(o).affine_inverse() * main.packs.place_of(t).origin - b[1]; return absf(l.x) < b[0].x + 0.5 and absf(l.z) < b[0].z + 0.5
func build() -> void:
	# ---- packs from before
	var W: World = main.world; ok("a pack from before is read as it was", words(MapPacks.read("res://maps/penny_loop").pack) == "6e98f15d61d9e497"); var old := MapPacks.fresh("Old one"); old.id = "old_one"
	old.things = [{"k": "tree", "t": "pine", "at": [10.0, 0.0, 12.5], "q": [0.0, 0.0, 0.0, 1.0], "s": [1.1]}, {"k": "sign", "text": "", "planks": [{"text": "Mill", "arrow": "left", "tag": ""}], "at": [20.0, 0.0, 12.5], "q": [0.0, 0.0, 0.0, 1.0]}]
	var h3 := words(MapPacks.parse(MapPacks.to_files(old)).pack); old.things.pop_back(); var h2 := words(MapPacks.parse(MapPacks.to_files(old)).pack); ok("packs of format 2 and 3 have the same hash as in 0.23", h3 == "b3b774aaff054b9a" and h2 == "c9f7f016384359b6", "%s %s" % [h3, h2]); ok("a moved tree alone is still format 2", MapPacks.format_of(old) == 2)
	for q in 300: old.things.append(old.things[0].duplicate(true))
	ok("more trees than older games allow: format 4", MapPacks.format_of(old) == 4 and MapPacks.parse(MapPacks.to_files(old)).wrong == "")
	# ---- every kind
	var start: Dictionary = print_of(true); await edit(MapPacks.fresh("Village")); var L := ed.layer; var P := ed.pose; var c := ground(30, -58); L.set_bare([[30.0, -58.0, 40.0]]); L.finish(); main.using_pad = true; var bare_: Dictionary = print_of(true); var most := 0
	var i := 0; var at_ := {}
	for t in MapProps.KINDS:
		var b := MapProps.baked(t); var tris := 0
		for s in b.mesh.get_surface_count(): tris += b.mesh.surface_get_array_index_len(s) / 3
		most = maxi(most, tris); print("      %-12s %5d triangles, %d surfaces, %d solid parts, %s" % [t, tris, b.mesh.get_surface_count(), b.solids.size(), b.half * 2.0]); ed.use("build"); ed.opt.group = MapProps.KINDS[t].group; ed.opt.prop = t; ed.opt.join = false; ed.opt.turn = 0.0; await aim_at(ground(c.x - 20 + (i % 6) * 8 + 4.0 * float(i / 6 % 2), c.z - 22 + (i / 6) * 12)); await tap(JOY_BUTTON_A); at_[t] = L.things.keys()[-1]; i += 1
	ok("every building and prop goes down with the controller", ed.used("prop") == MapProps.KINDS.size() and L.things.values().map(func(o): return o.t) == MapProps.KINDS.keys(), "%d kinds, %d triangles at most" % [ed.used("prop"), most]); ok("none is heavy to draw", most < 3500); await wait(3); L.finish(); var hollow := []; var deep := []
	for t in at_:
		var o: Dictionary = L.things[at_[t]]; var pl := L.place_of(o); var b := MapProps.baked(t); var hit := false; var g := P.gaps(o)
		for y in [0.25, 0.5, 0.9]: for x in [-0.98, -0.9, -0.5, 0.0, 0.5, 0.9]: var r := ray(pl * Vector3(b.half.x * x, b.half.y * y, b.half.z + 1.5), pl * Vector3(b.half.x * x, b.half.y * y, -b.half.z)); if r and L._still_nodes.values().any(func(l): return r.collider in l): hit = true
		if not hit: hollow.append(t)
		if g.x > 0.02 or g.x < -1.3: deep.append("%s %.2f" % [t, g.x])
	ok("all of them are solid", hollow.is_empty(), str(hollow)); ok("all of them stand on the ground", deep.is_empty(), str(deep))
	# ---- the tools that are there work on them
	ed.use("pick"); var k: int = at_.barrel; var o0: Dictionary = L.things[k].duplicate(true); await aim_at(L.place_of(o0).origin + Vector3.UP * 0.4, Vector3(0, 4, 5)); await tap(JOY_BUTTON_A); ok("a barrel can be chosen", ed.sel == [k], str(ed.sel)); ed.sel = [k]; P.chosen(); ed.ui.build(); ok("and has its name", ed.ui._right.get_child(0).get_child(0).text == "Chosen: barrel")
	for axis in 3: P.put_angle(axis, 40.0)
	var a := P.angles(k); ok("it turns around X, Y and Z", absf(a.x - 40) < 1 and absf(a.y - 40) < 1 and absf(a.z - 40) < 1, str(a)); ed.raise(-0.3); ok("goes into the ground", P.gaps(L.things[k]).x < -0.2); ed.raise(-9.0); ok("but never all the way", P.share(L.things[k]) < 0.96); ed.grow(1.5); ok("gets bigger", absf(L.things[k].s[0] - 1.5) < 0.01, "%s, tool %s, %s" % [L.things[k], ed.tool, ed.sel]); ed.grow(9.0); ok("not without end", L.things[k].s[0] == MapProps.BIG); ed.level(); ed.drop(); ok("stands on the ground again", absf(P.gaps(L.things[k]).x) < 0.2 and MapPose.basis_of(L.things[k]).y.y > 0.999, P.words(L.things[k])); P.put_back(); ok("Put it back does", L.things[k] == o0)
	var n := ed.used("prop"); await key(KEY_D, true); ok("copied", ed.used("prop") == n + 1); await key(KEY_DELETE); ok("deleted", ed.used("prop") == n); ed.step(true); ed.step(true); ok("undone", ed.used("prop") == n and L.things[k] == o0); ed.sel = [k]; var g2 := {"from": L.place_of(o0).origin, "was": {k: o0}}; ed._drag = g2; L.dragging = true; ed.aim = {"ok": true, "pos": g2.from + Vector3(40, 0, 0), "thing": 0}; ed._do_drag(); ed._end_drag(); L.finish(); await wait(2); var far := L.place_of(L.things[k]).origin; ok("dragged to another square: gone here, solid there", ray(g2.from + Vector3(1.5, 0.5, 0), g2.from + Vector3(0, 0.5, 0)).is_empty() and not ray(far + Vector3(1.5, 0.5, 0), far + Vector3(0, 0.5, 0)).is_empty()); ed.step(true); ed.redo.clear(); ed.cancel(); main.using_pad = true
	# ---- on a slope, and in a row
	var hill := Vector3.ZERO
	for q in 4000: var p := Vector3(-700 + (q % 63) * 22.0, 0, -700 + (q / 63) * 22.0); var ny := W.normal(p.x, p.z).y; if ny < 0.95 and ny > 0.92 and W.water_depth(ground(p.x, p.z)) == 0.0: hill = ground(p.x, p.z); break
	ed.use("build"); ed.opt.prop = "cabin"; ed.opt.turn = 30.0; var cabin := ed.make(hill); var pl := L.place_of(cabin); var gap := -9.0; var half: Vector3 = MapProps.baked("cabin").half
	for x in [-1, 1]: for z in [-1, 1]: var w: Vector3 = pl * Vector3(half.x * x, 0, half.z * z); gap = maxf(gap, w.y - L.top(w.x, w.z))
	ok("a cabin on a hill stands upright and no corner hangs in the air", absf(gap) < 0.03 and pl.basis.y.y > 0.999 and P.gaps(cabin).x < -0.5, "%.2f, %s" % [gap, P.words(cabin)])
	ed.opt.prop = "fence"; ed.opt.join = true; ed.opt.turn = 0.0; var made := []
	for q in 5: var p := hill + Vector3(q * 4.0, 0, 2.5 * sin(q)); p.y = L.top(p.x, p.z); ed.aim = {"ok": true, "pos": p, "thing": 0}; ed._put_one(); made.append(L.things.keys()[-1])
	var worst := 0.0; var up := 0.0
	for q in 4:
		var near := 9.0
		for s in [-1, 1]: for u in [-1, 1]: var v: Vector3 = L.place_of(L.things[made[q]]) * Vector3(2.0 * s, 0, 0); var w: Vector3 = L.place_of(L.things[made[q + 1]]) * Vector3(2.0 * u, 0, 0); if Vector2(v.x - w.x, v.z - w.z).length() < near: near = Vector2(v.x - w.x, v.z - w.z).length(); up = maxf(up, absf(v.y - w.y))
		worst = maxf(worst, near)
	ok("fences join end to end, up a hill too", worst < 0.12, "%.2f m apart, %.2f m of a step" % [worst, up])
	# ---- one tree
	ed.use("tree"); ed.opt.plant = "one"; ed.opt.tree = "birch"; ed.opt.tree_size = 1.3; var tp := ground(c.x + 12, c.z + 26); await aim_at(tp); await tap(JOY_BUTTON_A); L.finish(); await wait(3); k = L.things.keys()[-1]; var tr: Vector3 = L.place_of(L.things[k]).origin; ok("a tree goes down", L.things[k].k == "tree" and L.things[k].t == "birch" and L.things[k].s == [1.3]); var hit := ray(tr + Vector3(3, 1, 0), tr + Vector3(0, 1, 0)); ok("its trunk is solid", hit and absf(hit.position.x - tr.x) < 0.45)
	var an = W.find_anchor(tr + Vector3(9, 1, 0), Vector3.LEFT); ok("a winch takes it", an != null and Vector2(an.x - tr.x, an.z - tr.z).length() < 0.6, str(an)); ed.use("pick"); await aim_at(tr + Vector3.UP * 1.5, Vector3(0, 3, 7)); await tap(JOY_BUTTON_A); ok("and it can be chosen", ed.sel == [k]); P.put_angle(0, 25.0); await wait(2); var tip: Vector3 = L.place_of(L.things[k]) * Vector3(0, 3.0, 0); ok("a leaning tree is solid where it leans", not ray(tip + Vector3(2, 0, 0), tip).is_empty()); ed.step(true); ed.sel = [k]; ed.grow(1.2); ok("a tree gets bigger too", absf(L.things[k].s[0] - 1.56) < 0.01, str(L.things[k].s)); ed.step(true); ed.cancel()
	# ---- a wood
	var open_ := ground(30, -58); ed.use("tree"); ed.opt.plant = "paint"; ed.opt.tree = "both"; ed.opt.gap = 4.0; ed.opt.full = 1.0; ed.opt.tree_brush = 14.0; n = ed.used("tree"); var steps := ed.undo.size(); await aim_at(open_, Vector3(0, 40, 25)); await pad_key(JOY_BUTTON_A); await frames(12); await pad_key(JOY_BUTTON_A, false); L.finish(); var wood := L.things.values().filter(func(o): return o.k == "tree"); var got := wood.size() - n; ok("the brush plants a patch, in one step", got > 12 and ed.undo.size() == steps + 1, "%d trees" % got); var tight := 9.0; var bad := 0
	for x in wood: for y in wood: if not is_same(x, y): tight = minf(tight, Vector2(x.at[0] - y.at[0], x.at[2] - y.at[2]).length())
	for x in wood: if W.path_at(Vector3(x.at[0], 0, x.at[2])) > 0.35 or L.things.values().any(func(o): return o.k == "prop" and inside(x, o)): bad += 1
	ok("they keep their distance and keep off trails and buildings", tight > 1.6 and bad == 0, "%.1f m" % tight); ok("both kinds", wood.any(func(o): return o.t == "pine") and wood.any(func(o): return o.t == "birch")); await pad_key(JOY_BUTTON_A); await frames(6); await pad_key(JOY_BUTTON_A, false); L.finish(); var more := ed.used("tree") - n - got; ok("once more over the same place adds few", more < got * 0.5, "%d more" % more)
	if more > 0: ed.step(true)
	ed.step(true); L.finish(); ok("one undo takes the wood away", ed.used("tree") == n); ed.step(false); L.finish(); ok("and redo plants it again", ed.used("tree") == n + got); ed.redo.clear()
	ed.opt.plant = "erase"; ed.opt.tree_brush = 5.0; ed.opt.tree_all = false; ed.ui.build(); var gone0 := L.gone.size(); var props := ed.used("prop"); n = ed.used("tree"); await pad_key(JOY_BUTTON_A); await frames(5); await pad_key(JOY_BUTTON_A, false); L.finish(); ok("the eraser takes trees and nothing else", ed.used("tree") < n and ed.used("prop") == props and L.gone.size() == gone0, "%d gone" % (n - ed.used("tree"))); ed.step(true); ok("undone", ed.used("tree") == n); ed.redo.clear(); var wild: Dictionary = own_near("tree", Vector3(30, 0, -58), 200.0).filter(func(e): return L.own.there(e))[0]; ed.opt.tree_all = true; await aim_at(ground(wild.id[2], wild.id[3])); await pad_key(JOY_BUTTON_A); await frames(4); await pad_key(JOY_BUTTON_A, false); L.finish(); ok("or the map's own too, if asked", not L.own.there(wild) and L.gone.size() > gone0); ed.step(true); ed.redo.clear()
	# ---- hidden trees, mud colours
	ed.use("pick"); ed.trees(); ok("Hide trees hides these too", L._still_nodes.values().all(func(l): return l.all(func(x): return not x.has_meta("tree") or not x.visible))); ed.use("tree"); ok("the Tree tool shows them again", not L.no_trees and L._still_nodes.values().all(func(l): return l.all(func(x): return not x.has_meta("tree") or x.visible))); ed.use("mud"); ok("mud colours: these trees turn thin too", ed.depth_on() and L._still_nodes.values().any(func(l): return l.any(func(x): return x.has_meta("tree") and x.material_override == W.tree_mat))); ed.use("pick")
	# ---- the ground moves under them
	var cb: int = at_.crate; var y0 := L.place_of(L.things[cb]).origin.y; ed.use("ground"); ed.opt.ground = "up"; ed.opt.power = 1.0; ed.opt.ground_size = 8.0; await aim_at(L.place_of(L.things[cb]).origin, Vector3(0, 25, 12)); await pad_key(JOY_BUTTON_A); await frames(30); await pad_key(JOY_BUTTON_A, false); L.finish(); await wait(3); var cp: Vector3 = L.place_of(L.things[cb]).origin; ok("a crate goes up with the ground, and is solid there", cp.y > y0 + 0.3 and not ray(cp + Vector3(2, 0.5, 0), cp + Vector3(0, 0.5, 0)).is_empty(), "%.2f m" % (cp.y - y0)); ed.step(true); L.finish(); ed.redo.clear()
	# ---- the controller reaches all of it
	for t in ["tree", "build"]:
		for m in (["one", "paint", "erase"] if t == "tree" else ["build", "fence", "camp", "yard"]):
			ed.use(t); ed.opt["plant" if t == "tree" else "group"] = m; if t == "build": ed.opt.prop = MapProps.of_group(m)[0]
			ed.ui.build(); ed.ui.row = 0; var before: String = str(ed.opt)
			for q in ed.ui.rows.size() - 1: await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_DPAD_RIGHT)
			ok("%s, %s: the D-pad changes its settings" % [t, m], str(ed.opt) != before, "%d rows" % ed.ui.rows.size())
	await key(KEY_V); ok("V is the Tree tool", ed.tool == "tree"); await key(KEY_Y); ok("Y is the Building tool", ed.tool == "build"); await key(KEY_6); ok("and 6 is still Stamp", ed.tool == "stamp"); main.using_pad = true; ed.opt.under = {"rock": 0.22, "log": 0.08, "tire": 0.03, "sign": 0.0, "tree": 0.025, "build": 0.0}; ed.opt.wild = 1; ed.opt.tree_size = 1.0; ed.opt.prop_size = 1.0
	# ---- a truck against a block, and the winch on a cabin
	var road := ground(c.x, c.z + 60); for q in 300: var p := ground(-300 + (q % 20) * 30.0, -300 + (q / 20) * 30.0); if W.normal(p.x, p.z).y > 0.995 and W.water_depth(p) == 0.0 and W.mud.thick(p.x, p.z) == 0.0 and own_near("tree", p, 14.0).is_empty() and own_near("rock", p, 14.0).is_empty(): road = p; break
	var wall := ed.number(); ed.change("x", {wall: MapEditor.tidy({"k": "prop", "t": "block", "at": [road.x, 0.0, road.z - 6.0], "q": [0.0, 0.0, 0.0, 1.0], "s": [2.0]})}); L.finish(); ed.look_from(road + Vector3(0, 9, 1), road); ed.opt.built = false; ed.drive(); var truck: Truck = main.truck; truck.place(ground(road.x, road.z) + Vector3.UP * 1.2, 0.0); await wait(120); bot.active = true; truck.handbrake = false; truck.throttle = 0.6; await wait(420); bot.active = false; var z := truck.global_position.z; ok("a truck is stopped by a concrete block", z > road.z - 6.0 and z < road.z - 0.4 and truck.global_basis.y.y > 0.7, "%.1f m on" % (road.z - z)); truck.throttle = 0.0; an = W.find_anchor(ground(road.x, road.z), Vector3.FORWARD); ok("a winch holds on to it too", an != null); ed.stop_drive(); ed.step(true); ed.redo.clear()
	# ---- save, read, play, share
	ed.info.about = "x"; L.finish(); var pk := L.pack(ed.info); var back := MapPacks.parse(MapPacks.to_files(pk)); ok("kept in the pack, format 4", back.wrong == "" and words(back.pack) == words(pk) and MapPacks.format_of(pk) == 4, back.wrong); var full: Dictionary = print_of(true); var st := still_print(); ed.save(); var id: String = ed.info.id; ed.leave(); await wait(3); var d := differ(start, print_of(true)); ok("leaving puts the map back", d in ["", "logs"] and main.packs._still_nodes.is_empty(), d)
	MapPacks.set_on(id, true); main.packs.play(); d = differ(full, print_of(true)); ok("switched on, the game has the same map", d in ["", "logs", "solid", "solid, logs", "logs, solid"] and still_print() == st, d); var mine := MapPacks.list_hash(); var zip: String = MapPacks.export_zip(id)[0]; MapPacks.set_on(id, false); main.packs.play(); d = differ(start, print_of(true)); ok("switched off, it is the map again", d in ["", "logs"] and main.packs._still_nodes.is_empty(), d); MapPacks.erase(id); ok("a friend without it is told so", "Village" in MapPacks.missing(mine)); MapPacks.import(zip); MapPacks.set_on(id, true); main.packs.play(); ok("a friend who imports it can join and has the same trees and buildings", MapPacks.missing(mine) == "" and still_print() == st); MapPacks.set_on(id, false); main.packs.play()
	# ---- two people
	var A := MapPacks.fresh("One"); A.id = "aa_one"; var B := MapPacks.fresh("Two"); B.id = "bb_two"; var Q := [0.0, 0.0, 0.0, 1.0]; A.things = [{"k": "prop", "t": "garage", "at": [30.0, 0.0, -58.0], "q": Q, "s": [1.0]}, {"k": "prop", "t": "bench", "at": [60.0, 0.0, -58.0], "q": Q, "s": [1.0]}]; B.things = [{"k": "tree", "t": "pine", "at": [35.0, 0.0, -56.0], "q": Q, "s": [1.0]}, {"k": "tree", "t": "birch", "at": [68.0, 0.0, -58.0], "q": Q, "s": [1.0]}]; ok("test packs", MapPacks.write(A) == "" and MapPacks.write(B) == "")
	var T := PackCombine.in_order([MapPacks.read("user://maps/aa_one").pack, MapPacks.read("user://maps/bb_two").pack]); var sp := PackCombine.look(T); ok("Combine sees a tree inside a garage, and not one beside a bench", sp.size() >= 1 and sp.all(func(s): return absf(s.at[0] - 33.0) < 14.0), str(sp.map(func(s): return s.at))); var kp := []; kp.resize(sp.size()); kp.fill(PackCombine.BOTH); var C: Dictionary = PackCombine.make(T, sp, kp); C.pack.id = "cc_all"; ok("combined: all four", C.wrong.is_empty() and C.pack.things.size() == 4 and MapPacks.write(C.pack) == ""); kp.fill(0); var K: Dictionary = PackCombine.make(T, sp, kp).pack; ok("keep one: the garage stays, the tree in it goes", K.things.size() == 3 and K.things.any(func(o): return o.t == "garage") and not K.things.any(func(o): return o.t == "pine"))
	MapPacks.set_on("aa_one", true); MapPacks.set_on("bb_two", true); main.packs.play(); st = still_print(); MapPacks.set_on("aa_one", false); MapPacks.set_on("bb_two", false); MapPacks.set_on("cc_all", true); main.packs.play(); ok("the same world as both", still_print() == st); MapPacks.set_on("cc_all", false); main.packs.play()
	await edit(MapPacks.read("user://maps/aa_one").pack); L = ed.layer; ed.show_others(["bb_two"]); L.finish(); var blue := 0
	for l in L._still_nodes.values(): for x in l: if x is MultiMeshInstance3D and x.material_overlay == MapLayer.tint(): blue += 1
	ok("trees of others are shown in blue and not saved with ours", blue == 4 and L.pack(ed.info).things.size() == 2, "%d" % blue); ed.show_others([]); L.finish(); ok("and go again", L._still_nodes.values().all(func(l): return l.all(func(x): return not x is MultiMeshInstance3D or x.material_overlay == null)))
	ed.change_trail("t", 900, {"name": "Through it", "stars": 1.0, "width": 3.0, "pts": [[30.0, -90.0], [30.0, -60.0], [30.0, -30.0]]}); ok("the checker sees a trail through a building", MapCheck.look(ed).any(func(x): return "Garage stands on Through it" in x.text)); ed.undo.clear(); ed.saved_at = 0; ed.leave(); await wait(3)
	for x in ["aa_one", "bb_two", "cc_all", id]: MapPacks.erase(x)
	# ---- as many as there may be
	var F := MapPacks.fresh("Full"); F.id = "ff_full"; var ks := MapProps.KINDS.keys(); var r := RandomNumberGenerator.new(); r.seed = 3
	for q in MapPacks.LIMITS.tree: F.things.append({"k": "tree", "t": MapOwn.TREES[q % 2], "at": [-100.0 + (q % 40) * 5.0, 0.0, -200.0 + (q / 40) * 5.0], "q": Q, "s": [1.0]})
	for q in MapPacks.LIMITS.prop: F.things.append({"k": "prop", "t": ks[q % ks.size()], "at": [150.0 + (q % 20) * 8.0, 0.0, -200.0 + (q / 20) * 12.0], "q": Q, "s": [1.0]})
	ok("a full pack can be written", MapPacks.write(F) == "", "%d kB" % (MapPacks.things_text(F).length() / 1024)); MapPacks.set_on("ff_full", true); var t0 := Time.get_ticks_msec(); main.packs.play(); var ms := Time.get_ticks_msec() - t0; var nodes: int = main.packs._still_nodes.values().reduce(func(n_, l): return n_ + l.size(), 0); ok("switching a full one on is quick, and it is few nodes", ms < 9000 and nodes < 700, "%d ms, %d nodes for %d things" % [ms, nodes, F.things.size()]); MapPacks.set_on("ff_full", false); main.packs.play()
	await edit(MapPacks.read("user://maps/ff_full").pack); L = ed.layer; ed.use("tree"); ed.opt.plant = "paint"; ed.opt.tree_brush = 20.0; ed.opt.gap = 3.0; ed.opt.full = 1.0; await aim_at(ground(30, -58), Vector3(0, 40, 25)); await tap(JOY_BUTTON_A); ok("no more than a pack can have, and it says so", ed.used("tree") == MapPacks.LIMITS.tree and "most trees" in ed.ui._toast.text, ed.ui._toast.text); ed.use("pick"); var x0: int = L.things.keys()[60]; var ob: Dictionary = L.things[x0].duplicate(true); t0 = Time.get_ticks_usec(); L.dragging = true
	for q in 20: ob = ob.duplicate(true); ob.at[0] += 0.05; L.put(x0, ob); L.settle()
	L.dragging = false; ok("moving one tree in a full pack is smooth", (Time.get_ticks_usec() - t0) / 20 < 12000, "%.1f ms" % ((Time.get_ticks_usec() - t0) / 20000.0)); ed.undo.clear(); ed.saved_at = 0; ed.leave(); await wait(3); MapPacks.erase("ff_full"); d = differ(start, print_of(true)); ok("at the end it is the plain map", d in ["", "logs"], d)
	# ---- files from strangers
	var good := MapPacks.to_files(C.pack); for q in [["a building that is not there", func(o): o.t = "res://evil.tscn"], ["no kind", func(o): o.erase("t")], ["far too big", func(o): o.s = [50.0]], ["no size", func(o): o.erase("s")], ["a size that is text", func(o): o.s = ["1"]], ["three sizes", func(o): o.s = [1.0, 1.0, 1.0]], ["in the sky", func(o): o.at[1] = 500.0], ["turned in a way that cannot be", func(o): o.q = [0.0, 0.0, 0.0, 0.0]]]:
		var f := good.duplicate(); var j = JSON.parse_string(f["things.json"].get_string_from_utf8()); q[1].call(j.things.filter(func(o): return o.k == "prop")[0]); f["things.json"] = JSON.stringify(j).to_utf8_buffer(); var res := MapPacks.parse(f); ok("refused: " + q[0], res.wrong != "", res.wrong)
	var many := C.pack.duplicate(true) as Dictionary; for q in MapPacks.LIMITS.prop: many.things.append(A.things[1].duplicate(true))
	var e := MapPacks.parse(MapPacks.to_files(many)).wrong as String; ok("refused: too many buildings", e != "", e); var extra := C.pack.duplicate(true) as Dictionary; extra.things[0].script = "evil"; ok("what does not belong there is left out", not "evil" in MapPacks.things_text(MapPacks.parse(MapPacks.to_files(extra)).pack))
## Two players on a pack with trees and buildings: -- --mapnet=host --port=7861   and   -- --mapnet=127.0.0.1:7861 --port=7861
func duo() -> void:
	var host: bool = bot.arg("mapnet") == "host"; var net: Net = main.net; main.settings.name = "Sam" if host else "Ben"; main.jobs.quiet = true; main.jobs.wipe(); var tell := func(nm: String, good: bool, note := "") -> void: ok(("Host: " if host else "Ben: ") + nm, good, note)
	var pause := func(s: float) -> void: await get_tree().create_timer(s).timeout
	var meet := func(n: int) -> bool: net._test_step.rpc(n); return await bot.until(func(): return net.test_step >= n, 90.0)
	var p := MapPacks.fresh("Shared farm"); p.id = "shared_farm"; var ks := MapProps.KINDS.keys(); for q in 60: p.things.append({"k": "prop" if q % 2 else "tree", "t": ks[q / 2 % ks.size()] if q % 2 else MapOwn.TREES[q / 2 % 2], "at": [-60.0 + (q % 10) * 14.0, 0.0, -170.0 + (q / 10) * 14.0], "q": [0.0, 0.0, 0.0, 1.0], "s": [1.0]})
	MapPacks.write(p); var use := func(yes: bool) -> void: MapPacks.set_on(p.id, yes); main.packs.play()
	if host: use.call(true); main.menu._go(); bot.active = true; await wait(30); main.menu.show_together(); await pause.call(0.3); main.menu._host(); print("Sam: READY")
	else:
		main.menu.show_together(); await pause.call(0.3); net.join(bot.arg("mapnet")); await bot.until(func(): return "Shared farm" in net.note or net.on, 120.0); tell.call("without the pack he is told which one he needs", not net.on and "Shared farm" in net.note, net.note)
		use.call(true); await pause.call(2.0); net.join(bot.arg("mapnet"))
	tell.call("connects", await bot.until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 120.0), net.note); bot.active = true
	if not net.on: get_tree().quit(); return
	await meet.call(1); var mine := still_print(); net._test_list.rpc(PackedFloat32Array([mine & 0xffff, (mine >> 16) & 0xffff])); await bot.until(func(): return net.has_meta("list"), 60.0); var theirs: PackedFloat32Array = net.get_meta("list", PackedFloat32Array()); tell.call("the same trees and buildings, to the centimetre", theirs == PackedFloat32Array([mine & 0xffff, (mine >> 16) & 0xffff]), "%d squares" % main.packs._still_nodes.size())
	# Ben drives into a concrete block, Sam sees him stopped there
	var road := ground(p.things[0].at[0] - 40.0, -100.0); for q in p.things: if q.t == "block": road = ground(q.at[0], q.at[2]); break
	if not host: var t: Truck = main.truck; t.place(road + Vector3(0, 1.2, 4.5), 0.0, Vector3.UP); await wait(120); t.throttle = 0.5; await wait(400); t.throttle = 0.0; t.handbrake = true; await wait(120); tell.call("a block stops his truck", t.global_position.z > road.z and t.global_position.z < road.z + 5.5, "%.1f m before it" % (t.global_position.z - road.z)); await meet.call(2)
	else: await meet.call(2); await pause.call(1.0); var g: Node3D = net.ghosts.values()[0]; tell.call("sees him stand before the block, not in it", g.global_position.z > road.z + 1.0 and Vector2(g.global_position.x - road.x, g.global_position.z - road.z).length() < 7.0, "%.1f m" % (g.global_position.z - road.z))
	await meet.call(3); await pause.call(1.0); print("MAPNET DONE ", fails, " failed"); get_tree().quit()
func draws(what: String) -> void: await frames(3); await RenderingServer.frame_post_draw; print("      drawn, %s: %d calls, %d thousand triangles" % [what, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
func build_pictures(snap: Callable, mouse: Callable) -> void:
	await edit(MapPacks.fresh("Old farm")); main.using_pad = false; var L := ed.layer; var c := ground(30, -58); L.set_bare([[30.0, -58.0, 26.0]]); L.finish(); ed._rng.seed = 5; var i := 0
	for t in MapProps.KINDS: ed.use("build"); ed.opt.join = false; ed.opt.prop = t; ed.opt.turn = -20.0; ed.aim = {"ok": true, "pos": ground(c.x - 18 + (i % 6) * 7.5, c.z - 16 + (i / 6) * 8), "thing": 0}; ed._put_one(); i += 1
	L.finish(); ed.use("pick"); ed.look_from(c + Vector3(1, 15, 27), c + Vector3(1, 0, -1)); await mouse.call(ground(c.x + 40, c.z + 20)); await snap.call("build_kinds"); ed.look_from(c + Vector3(-2, 5, 22), c + Vector3(1, 0.5, 4)); await snap.call("build_kinds_near"); ed.look_from(c + Vector3(-6, 5, 2), c + Vector3(-2, 1.0, -12)); await snap.call("build_kinds_far"); L.things.keys().map(func(k): L.put(k, null)); L.finish(); ed.undo.clear()
	var put_at := func(t: String, x: float, z: float, turn: float) -> void: ed.opt.prop = t; ed.opt.group = MapProps.KINDS[t].group; ed.opt.turn = turn; ed.aim = {"ok": true, "pos": ground(c.x + x, c.z + z), "thing": 0}; ed._put_one()
	ed.use("build"); for q in [["cabin", -6, -8, 15.0], ["shed", 7, -9, -20.0], ["outhouse", 13, -12, -30.0], ["pump", 10, 0, -90.0], ["barrels", 12.2, -2.5, 0.0], ["tire_stack", 10.5, -5.5, 0.0], ["tire_stack", 11.4, -5.9, 30.0], ["bench", -7.5, -3.6, 15.0], ["table", 0, 1, 40.0], ["campfire", -3, 4.5, 0.0], ["woodpile", -11.5, -6.5, 15.0], ["wagon", 5, 7, 60.0], ["crate", 4.2, -6.2, 10.0], ["notice", -12, 8, 25.0]]: put_at.call(q[0], q[1], q[2], q[3])
	ed.opt.join = true; ed.opt.turn = 0.0; for q in [[-16, 12], [-10, 12.4], [-6, 12.6], [-2, 12.4], [2, 12], [6, 11], [10, 9.5], [14, 7]]: put_at.call("fence", q[0], q[1], 0.0)
	L.finish(); ed.look_from(c + Vector3(-9, 13, 24), c + Vector3(1, 0, -1)); await frames(3); await mouse.call(ground(c.x + 17, c.z + 4)); await snap.call("build_fence"); ed.opt.prop = "tent"; ed.opt.group = "camp"; ed.opt.turn = 40.0; ed.ui.build(); await mouse.call(ground(c.x + 1, c.z + 6.5)); await snap.call("build_tool")
	ed.use("tree"); await mouse.call(ground(c.x - 2, c.z + 8)); await snap.call("tree_one"); ed.opt.plant = "paint"; ed.opt.tree = "both"; ed.opt.gap = 3.5; ed.opt.full = 0.8; ed.opt.tree_brush = 9.0; ed.ui.build(); ed.look_from(c + Vector3(-6, 30, 40), c + Vector3(2, 0, -8)); await frames(3)
	for q in [[-20, -20], [-8, -24], [6, -26], [20, -20], [26, -8]]: ed.aim = {"ok": true, "pos": ground(c.x + q[0], c.z + q[1]), "thing": 0}; ed.sow()
	ed._end_sow(); L.finish(); await mouse.call(ground(c.x - 22, c.z - 2)); await snap.call("tree_paint"); ed.opt.plant = "erase"; ed.opt.tree_all = true; ed.ui.build(); await mouse.call(ground(c.x + 10, c.z - 24)); await snap.call("tree_erase")
	ed.use("pick"); var k: int = L.things.keys()[0]; ed.sel = [k]; ed.pose.chosen(); ed.ui.build(); ed.look_from(c + Vector3(-4, 7, 9), c + Vector3(-5, 1, -8)); await mouse.call(ground(c.x + 3, c.z - 3)); await snap.call("build_chosen"); ed.cancel(); ed.ui.visible = false; ed.look_from(c + Vector3(-13, 4.5, 17), c + Vector3(1, 1.2, -6)); await snap.call("build_scene"); ed.look_from(c + Vector3(16, 3.5, 6), c + Vector3(-6, 1.5, -7)); await snap.call("build_scene2"); ed.ui.visible = true; ed.depth_any = true; L.show_depth(true); await snap.call("build_depth"); ed.depth_any = false; L.show_depth(false)
	main.using_pad = true; ed.use("build"); await snap.call("build_pad"); main.using_pad = false; ed.look_from(c + Vector3(6, 8, 22), c + Vector3(6, 0, 4)); ed.drive(); main.truck.place(ground(c.x + 7, c.z + 2) + Vector3.UP * 1.2, 0.6); await wait(90); await snap.call("build_drive"); ed.stop_drive(); ed.undo.clear(); ed.saved_at = 0; ed.leave(); await frames(3)
	await build_load(snap)
func build_load(snap: Callable) -> void:      # alone: --only=load
	# how much there is to draw: the same view without and with a full pack in it
	var F := MapPacks.fresh("Full"); F.id = "ff_full"; var ks := MapProps.KINDS.keys(); await edit(MapPacks.fresh("Empty")); var view := func(): ed.look_from(ground(60, 0) + Vector3(0, 14, 0), ground(60, -80)); await frames(4)
	await view.call(); await draws("empty pack"); ed.leave(); await frames(3)
	for q in MapPacks.LIMITS.tree: F.things.append({"k": "tree", "t": MapOwn.TREES[q % 2], "at": [-40.0 + (q % 40) * 5.0, 0.0, -230.0 + (q / 40) * 5.0], "q": [0.0, 0.0, 0.0, 1.0], "s": [1.0]})
	await edit(F); await view.call(); await draws("1500 trees"); for q in MapPacks.LIMITS.prop: ed.layer.put(9000 + q, {"k": "prop", "t": ks[q % ks.size()], "at": [-20.0 + (q % 20) * 8.0, 0.0, -160.0 + (q / 20) * 9.0], "q": [0.0, 0.0, 0.0, 1.0], "s": [1.0]})
	ed.layer.finish(); await view.call(); await draws("1500 trees and 300 buildings and props"); await snap.call("build_full"); ed.undo.clear(); ed.saved_at = 0; ed.leave(); await frames(3)
