class_name SignsTest
extends Node
## Checks for tags, posts, boards and the trail guide. test_driver.gd starts these: -- --signs      Pictures: -- --signpics=FOLDER [--only=day,night,hud,map,log] [--at=12] (needs a window)
var main
var bot: TestDriver
var fails := 0
func ok(nm: String, good: bool, note := "") -> void: fails += int(not good); print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
func wait(n: int) -> void:
	for k in n: await get_tree().physics_frame
func begin() -> void:
	var t0 := Time.get_ticks_msec(); await wait(5); main.menu._go(); bot.active = true; main.settings.fuel = false; main.jobs.quiet = true
	while not main.signs.ready_: await get_tree().process_frame
	print("SIGNS ready after %d ms: %s   %d crossings, %d boards, %d posts" % [Time.get_ticks_msec() - t0, main.signs.took, main.signs.crossings.size(), main.signs.boards.size(), main.signs.posts.size()])
func solo() -> void:
	await begin()
	if bot.arg("signs") == "bake": main.signs.bake(); print("SIGNS kept in data/signs.bin"); get_tree().quit(); return
	if bot.arg("signs") == "drive": await drive(); get_tree().quit(); return
	ok("data/signs.bin belongs to this map", main.signs.kept, "if not: -- --signs=bake"); tags(); posts(); boards(); await guide(); await options()
	print("SIGNS DONE ", fails, " failed"); get_tree().quit(int(fails > 0))
func tags() -> void:
	var S: TrailSigns = main.signs; var seen := {}; var nums := {}; var same := 0; var color := 0
	for t in S.trails: nums[t.num] = true; seen["%d %d" % [t.color, t.shape]] = seen.get("%d %d" % [t.color, t.shape], 0) + 1
	ok("every trail has its own number", nums.size() == S.trails.size() and S.trails.size() == main.world.data.trails.size() + main.side.list.size(), "%d trails, %d looks" % [nums.size(), seen.size()])
	var pairs := {}
	for u in S.trails.size():      # measured here again, not with the crossings the signs found
		for k in range(0, S.trails[u].pts.size()): for v in S.near(S.point(u, k), 4.0): if v != u: pairs[Vector2i(mini(u, v), maxi(u, v))] = true
	for p in pairs: var a: Dictionary = S.trails[p.x]; var b: Dictionary = S.trails[p.y]; color += int(a.color == b.color); same += int(a.color == b.color and a.shape == b.shape)
	ok("trails that meet never look the same", same == 0 and color == 0, "%d pairs, %d share a colour" % [pairs.size(), color])
	var close := 0
	for u in S.trails.size():
		var all := {}
		for k in range(0, S.trails[u].pts.size(), 5): for v in S.near(S.point(u, k), 30.0): if v > u and S.trails[v].color == S.trails[u].color and S.trails[v].shape == S.trails[u].shape: all[v] = true
		close += all.size()
	ok("and close neighbours neither", close == 0, "%d" % close)
func posts() -> void:
	var S: TrailSigns = main.signs; var w: World = main.world; var worst := 0.0; var where := ""; var near_ := 99.0; var wet := 0; var rock := 0; var hit := 0; var few := 0; var lo := 1e9
	for u in S.trails.size():
		var at := S.posts.filter(func(p): return u in p.tags).map(func(p): return p.s[u]); at.sort(); few += int(at.size() < 2); var last := 0.0
		for a in at + [S.length(u)]:
			if a - last > worst: worst = a - last; where = "%s at %d m" % [S.trails[u].name, a]
			last = a
		for k in range(1, at.size()): lo = minf(lo, at[k] - at[k - 1])
	ok("tags no more than 45 m apart on every trail", worst <= 45.0 and few == 0, "%.1f m on %s" % [worst, where])
	var all := S.posts.map(func(p): return [p.pos, 0.0])
	for b in S.boards: var x := Vector3(cos(b.yaw), 0, -sin(b.yaw)); for e in [-1.0, 0.0, 1.0]: all.append([b.pos + x * e * TrailSigns.PLANK.x * 0.5, 0.0])
	var ball := SphereShape3D.new(); ball.radius = 0.12; var ask := PhysicsShapeQueryParameters3D.new(); ask.shape = ball; ask.collision_mask = 1; var kinds := {}
	for a in all:
		var p: Vector3 = a[0]
		for u in S.trails.size():      # every trail, the slow way
			var P: PackedVector3Array = S.trails[u].pts
			for k in P.size() - 1: if absf(P[k].x - p.x) < 7.0 and absf(P[k].z - p.z) < 7.0: near_ = minf(near_, S._off(u, k, p))
		wet += int(w.water_depth(Vector3(p.x, w.height(p.x, p.z), p.z)) > 0.02)
		for up in [0.2, 0.7, 1.3]:
			ask.transform.origin = Vector3(p.x, w.height(p.x, p.z) + up, p.z)
			for h in main.get_world_3d().direct_space_state.intersect_shape(ask, 8): if not h.collider is RigidBody3D and h.rid not in S._ground(): rock += 1; kinds[h.collider.get_meta("kind", "other")] = p
		for q in range(0, w.trees.size(), 5): if absf(w.trees[q] - p.x) < 0.4 and absf(w.trees[q + 2] - p.z) < 0.4: hit += 1
	ok("nothing stands within 2.2 m of the middle of any trail", near_ > 2.2, "%.2f m, %d places" % [near_, all.size()]); ok("nor in water, rocks or trees", wet + rock + hit == 0, "%d %d %d %s" % [wet, rock, hit, str(kinds)])
	print("      closest tags on one trail %.1f m, %d posts carry more than one" % [lo, S.posts.filter(func(p): return p.tags.size() > 1).size()])
	var solid := S.find_children("*", "CollisionObject3D", true, false).size(); ok("a truck can drive over them", solid == 0)
func boards() -> void:
	var S: TrailSigns = main.signs; var missing := []; var wrong := 0; var arrows := 0; var turned := 0; var named := 0; var have := {}
	for b in S.boards: have[Vector2i(b.j, b.way)] = b
	for j in S.crossings.size():
		for w in S.crossings[j].ways.size(): if not have.has(Vector2i(j, w)): missing.append("%s at %s" % [S.trails[S.crossings[j].ways[w].who[0][0]].name, S.crossings[j].ways[w].at.round()])
	ok("a board on every way into every crossing", missing.is_empty(), "%d of %d missing %s" % [missing.size(), missing.size() + have.size(), str(missing.slice(0, 5))])
	var bad := []
	for b in S.boards:
		var C: Dictionary = S.crossings[b.j]; var W: Dictionary = C.ways[b.way]; var u: int = W.who[0][0]; var e: int = W.who[0][2]; var from := S.point(u, e + W.who[0][1] * (3 if S.trails[u].big else 5)); var out: Vector3 = (from - C.at) * Vector3(1, 0, 1)
		turned += int(Vector3(sin(b.yaw), 0, cos(b.yaw)).dot(out.normalized()) < 0.35); var want := 0
		for v in C.ways.size(): if v != b.way: want += C.ways[v].who.size()
		named += int(want != b.planks.size())
		for q in b.planks:      # drive on for 6 m past the crossing and see on which side that is
			var x: Array = C.ways[q.to].who.filter(func(x): return x[0] == q.u and x[1] == q.dir)[0]; var to := S.point(q.u, x[2] + q.dir * (2 if S.trails[q.u].big else 4)); var in_: Vector3 = (C.at - from) * Vector3(1, 0, 1); var on: Vector3 = (to - C.at) * Vector3(1, 0, 1); var a := Vector2(in_.x, in_.z).angle_to(Vector2(on.x, on.z)); arrows += 1
			if absf(wrapf(a - q.turn, -PI, PI)) > 0.75: wrong += 1; bad.append("%s to %s: %d says %d" % [S.trails[u].name, S.trails[q.u].name, rad_to_deg(a), rad_to_deg(q.turn)])
	ok("boards name every way on", named == 0, "%d arrows" % arrows); ok("and point the right way", wrong == 0, "%d wrong %s" % [wrong, str(bad.slice(0, 6))]); ok("and face whoever comes in", turned == 0, "%d" % turned)
	var alone := []      # does every place where trails part have a crossing?
	for u in S.trails.size():
		for k in S.trails[u].pts.size(): for v in S.near(S.point(u, k), 3.0): if v != u and not S.crossings.any(func(C): return TrailSigns.flat(C.at, S.point(u, k)) < C.r + 3.0): alone.append([u, v, k])
	var runs := {}
	for a in alone: var key := Vector2i(a[0], a[1]); runs[key] = runs.get(key, 0) + 1
	ok("shared ground lies between two crossings", runs.keys().all(func(q): return S.trails[q.x].big or runs[q] > 8), str(runs))
## Drive along every trail, both ways, without a truck: the guide has to pick it and stay on it.
func guide() -> void:
	var S: TrailSigns = main.signs; var G := TrailGuide.new(); G.main = main; G.signs = S; var lost := []; var late := []; var wrong := 0; var turns := 0; var silent := []; var back := 0; var aims := 0; var steps := 0; main.waypoint = null; main.jobs.track(0); var spent := 0
	for u in S.trails.size():
		for dir in [1, -1]:
			var L := S.length(u); G.cur = -1; G.why = ""; G._rode = {}; G._last = Vector3.INF; var s := 0.0; var first := -1.0; var swaps := 0; var said := {}; var alone := 0.0
			while alone < L and S.near(S.along(u, alone if dir > 0 else L - alone), 6.0).size() > 1: alone += 2.0      # on shared ground nobody can tell yet
			while s < L:
				var at: float = s if dir > 0 else L - s; var d: Vector3 = S.way(u, at) * dir; var p := S.along(u, at) + d.cross(Vector3.UP) * sin(s * 0.21) * 1.1; var t0 := Time.get_ticks_usec(); G.step(p, d.rotated(Vector3.UP, sin(s * 0.4) * 0.25), 0.1); spent += Time.get_ticks_usec() - t0; steps += 1; s += 0.5
				if G.cur == u:
					if first < 0.0: first = s
					back += int(G.dir != dir and s > first + 8.0)
					if s > first + 8.0 and s < L - 10.0: aims += int((S.along(u, clampf(G.s() + G.dir * 9.0, 0.0, L)) - p).dot(d) < 0.0)
					var n := G.next()
					if not n.is_empty(): said[n.j] = [G.hint(), n.turn]
				elif first >= 0.0: swaps += 1; first = -1.0
			if swaps > 0: lost.append("%s %d" % [S.trails[u].name, dir])
			if first < 0.0 or first > alone + 30.0: late.append("%s %d: %d m" % [S.trails[u].name, dir, first])
			for q in S.stops[u]:      # was the turn at each crossing named, and is it the real one?
				if q.from < 0 or q.to < 0: continue
				var here: float = S.trails[u].run[q.a if dir > 0 else q.b]
				if (here if dir > 0 else L - here) < maxf(first, 0.0) + 12.0: continue
				if not said.has(q.j): silent.append(S.trails[u].name); continue
				turns += 1; var a := S.along(u, S.trails[u].run[q.a if dir > 0 else q.b] - dir * 5.0); var m := S.point(u, q.mid); var b := S.along(u, S.trails[u].run[q.b if dir > 0 else q.a] + dir * 5.0); var real := Vector2(m.x - a.x, m.z - a.z).angle_to(Vector2(b.x - m.x, b.z - m.z))
				if absf(real) > 0.9 and signf(real) != signf(said[q.j][1]) or absf(wrapf(real - said[q.j][1], -PI, PI)) > 0.95: wrong += 1; print("      %s %d at %s: really %d, said %s (%d)" % [S.trails[u].name, dir, m.round(), rad_to_deg(real), said[q.j][0], rad_to_deg(said[q.j][1])])
	ok("the guide stays on one trail, along all %d, both ways" % S.trails.size(), lost.is_empty(), str(lost)); ok("and picks it up soon", late.is_empty(), str(late)); ok("knows which way we go, and points there", back == 0 and aims == 0, "%d %d" % [back, aims])
	ok("names the turn at every crossing", silent.is_empty(), "%d turns, silent: %s" % [turns, str(silent)]); ok("and it is the right one", wrong == 0, "%d wrong" % wrong); ok("costs next to nothing", spent / steps < 400, "%d us, ten times a second" % (spent / steps))
	# leaving a trail is said once
	var u := S.find("Tailbone") if S.find("Tailbone") >= 0 else S.trails.size() - 1; G.cur = -1; G._rode = {}; G._last = Vector3.INF; var mid := S.length(u) * 0.5; var told := 0
	for k in 40: G.step(S.along(u, mid + k * 0.5), S.way(u, mid), 0.1)
	var was := G.cur; var p := S.along(u, mid + 20.0); var side := S.way(u, mid + 20.0).cross(Vector3.UP)
	for k in 80: G.note = ""; G.step(p + side * k * 0.4, side, 0.1); told += int(G.note.begins_with("You left"))
	ok("leaving a trail is said once", was == u and told == 1, "%d times" % told); G.free()
	# picked on the map
	var M: TrailGuide = S.guide; main.menu.show_map(); await get_tree().process_frame; await get_tree().process_frame; var V: MapView = main.menu.map_rect; main.using_pad = true
	if V._lines.is_empty(): V._lay(S, V._r())
	V.aim = (V._spots.filter(func(q): return q[0] == u)[0][1] - V._r().position) / V._r().size; V.mark(V.aim); ok("a click on a trail follows it", M.chosen == u and main.waypoint == null and main.jobs.tracked == 0, str(M.chosen)); M.step(main.truck.global_position, Vector3.FORWARD, 0.1); ok("from far away too", M.cur == u and M.why == "map" and M.away > 12.0, "%d m" % M.away)
	V.mark(V.aim); ok("a second click lets go", M.chosen == -1); V.mark(V.aim); main.menu.pad_button(JOY_BUTTON_X); ok("X lets go too", M.chosen == -1); main.menu.back(); main.using_pad = false
	M.follow(u); main.trail = 0; main.gates = main.gates_of(0); M.step(main.starts[0], Vector3.FORWARD, 0.1); ok("a trail run comes before everything", M.cur == 0 and M.why == "run"); main.trail = -1; M.follow(u); var n := 0.0
	while n < S.length(u): M.step(S.along(u, n), S.way(u, n), 0.1); n += 0.5
	ok("at its end a followed trail is done", M.chosen == -1 and M.note.begins_with("The end"), M.note)
## With a real truck on the ground: -- --signs=drive [--list=3,17]
func drive() -> void:
	var T := SideTest.new(); T.main = main; T.bot = bot; add_child(T); var S: TrailSigns = main.signs; var log_ := []
	var watch := func() -> void: if log_.is_empty() or log_[-1][0] != S.guide.cur: log_.append([S.guide.cur, S.guide.k])
	get_tree().physics_frame.connect(watch)
	for i in Array((bot.arg("list") if bot.arg("list") != "" else "4,21,24").split(",")).map(func(x): return int(x)):
		log_.clear(); T.use("ridgeback", SideTest.BUILT); var r: Dictionary = await T.ride(i); var u := S.num(false, i); var from := log_.find(log_.filter(func(q): return q[0] == u)[0]) if log_.any(func(q): return q[0] == u) else -1
		ok("the guide stays with a driven truck on %s" % S.trails[u].name, r.done and from >= 0 and log_.slice(from + 1).all(func(q): return q[1] > S.trails[u].pts.size() - 8 or q[0] == u), "%.0f s, %d crossings  %s" % [r.time, S.stops[u].size(), str(log_.map(func(q): return "%s from %d" % [S.trails[q[0]].name if q[0] >= 0 else "none", q[1]]))])
	get_tree().physics_frame.disconnect(watch)
func options() -> void:
	main.menu.show_help(); await wait(2); var b: Array = main.menu._buttons().filter(func(b): return b.text.begins_with("Trail guide")); ok("a switch on the Controls page", b.size() == 1 and b[0].text == "Trail guide: on"); b[0].pressed.emit(); await get_tree().process_frame; ok("it turns the guide off", not main.signs.guide.on() and main.signs.guide.draw(main.hud, 0, 0, 0) == 0.0); main.menu._flip_guide(); ok("and on", main.signs.guide.on()); main.menu.back()
	for p in [0, 4]: main.menu.log_page = p; main.menu.show_log(); await wait(2); ok("the Logbook shows the tags", main.menu.holder.find_children("*", "Control", true, false).filter(func(c): return c is TrailSigns.Icon).size() == [main.world.data.trails.size(), main.side.list.size()][int(p == 4)])
	main.menu.back(); main.menu.back()

func pictures(dir: String) -> void:
	await begin(); main.jobs.board.clear(); main.hour = 10.5; var S: TrailSigns = main.signs; var t: Truck = main.truck; var only := bot.arg("only"); main.world.weather.rain(0.0, true)
	main.hud._left = 0.0; RenderingServer.render_loop_enabled = false      # only draw what is looked at: a computer without a graphics card is slow
	var snap := func(nm: String) -> void:
		RenderingServer.render_loop_enabled = true
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); RenderingServer.render_loop_enabled = false; print("PIC ", nm)
	if only == "" or "atlas" in only: (S.picture() as ImageTexture).get_image().save_png(dir + "/atlas.png")
	var list := range(S.crossings.size()); list.sort_custom(func(a, b): return S.crossings[a].ways.size() > S.crossings[b].ways.size()); var pick := []
	if bot.arg("at") != "": pick = Array(bot.arg("at").split(",")).map(func(x): return int(x))
	else: pick = [list[0], list[list.size() / 4], list[list.size() / 2], list[list.size() * 3 / 4]]
	for j in pick:
		var C: Dictionary = S.crossings[j]; var W: Dictionary = C.ways[mini(int(bot.arg("way")), C.ways.size() - 1)]; var u: int = W.who[0][0]; var s: float = S.trails[u].run[W.who[0][2]]; print("CROSSING %d %s %s r %.0f" % [j, C.at.round(), str(C.ways.map(func(w): return w.who.map(func(x): return S.trails[x[0]].name))), C.r])
		for when in ["day", "night"]:
			if only != "" and not when in only: continue
			main.hour = 10.5 if when == "day" else 22.5; t.lights_on = when == "night"; S.guide.cur = -1; S.guide._rode = {}
			var from := clampf(s + W.who[0][1] * 34.0, 2.0, S.length(u) - 2.0); var p := S.along(u, from); var d: Vector3 = -S.way(u, from) * W.who[0][1]; t.place(p + Vector3.UP * 1.0, atan2(-d.x, -d.z), main.world.normal(p.x, p.z)); t.handbrake = true; main.cam_yaw = 0.0; main.cam_pitch = 0.0
			for far in [28.0, 22.0, 16.0, 8.0]:      # come closer, so that the guide knows where we are
				var q := clampf(s + W.who[0][1] * far, 2.0, S.length(u) - 2.0); p = S.along(u, q); d = -S.way(u, q) * W.who[0][1]; t.place(Vector3(p.x, main.world.height(p.x, p.z) + 0.9, p.z), atan2(-d.x, -d.z), main.world.normal(p.x, p.z))
				for i in 6: S.guide.step(p - d * (6 - i), d, 0.1)
				S.guide.step(p, d, 0.1); await wait(90 if far in [16.0, 8.0] else 4)
				if far in [16.0, 8.0]: main.cam_pos = t.global_position - d * 7.4 + Vector3.UP * 3.0; await wait(60); main.hud._left = 0.0; await snap.call("%s_%d_%d" % [when, j, far])
	main.hour = 10.5; t.lights_on = false
	if only == "" or "hud" in only:
		var best := []      # a sharp turn on a side trail, and a trail picked on the map that is far away
		for u in S.trails.size():
			for q in S.stops[u]:
				if S.trails[u].big or q.from < 0 or q.to < 0 or q.a < 20: continue
				var a := absf(S.turn(q.j, q.from, q.to)); if a < 1.9 and (best.is_empty() or a > best[2]): best = [u, q, a]
		var u: int = best[0]; var s: float = S.trails[u].run[best[1].a]; print("TURN on ", S.trails[u].name)
		for far in [20.0, 5.0]:
			var p := S.along(u, s - far); var d := S.way(u, s - far); t.place(Vector3(p.x, main.world.height(p.x, p.z) + 0.9, p.z), atan2(-d.x, -d.z), main.world.normal(p.x, p.z)); S.guide.cur = -1; S.guide._last = Vector3.INF
			for i in 30: S.guide.step(S.along(u, s - far - 15.0 + i * 0.5), d, 0.1)
			main.cam_yaw = 0.0; await wait(80); main.cam_pos = t.global_position - d * 7.4 + Vector3.UP * 3.0; await wait(60); main.hud._left = 0.0; await snap.call("hud_turn_%d" % far)
		main.to_camp(); S.guide.follow(S.find("No Mercy")); await wait(150); await snap.call("hud_far"); S.guide.follow(-1)
	if only == "" or "map" in only:
		main.save.sides = {main.side.list[0].name: 1, main.side.list[9].name: 3}; main.using_pad = true; main.menu.show_map(); await wait(20); var V: MapView = main.menu.map_rect; V.aim = (V._spots[-6][1] - V._r().position) / V._r().size; await wait(10); await snap.call("map"); main.menu.back()
	if only == "" or "log" in only: main.menu.log_page = 4; main.menu.show_log(); await wait(10); await snap.call("log_sides"); main.menu.log_page = 0; main.menu.show_log(); await wait(10); await snap.call("log_trails"); main.menu.show_help(); await wait(10); await snap.call("help"); main.menu.show_pause(); await wait(10); await snap.call("pause")
	get_tree().quit()
