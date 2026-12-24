class_name BigTrailsTest
extends SideTest
## Test drives over the side trails that tools/bigtrails.py built. --map=FOLDER is the built map.
##   -- --bigtrails=check                 do they lie on the ground, is the way free, is the mud there, does riding one pay
##   -- --bigtrails=drive [--only=NAME or ID] [--from= --to=] [--stock] [--truck=] [--out=FILE]      every trail both ways. FILE gets a line HELP <id> <metres> for every place where the truck needed help
##   -- --bigtrails=FOLDER                pictures of every kind of obstacle (needs a window)
const TIRED := {"engine": 1, "tires": 1, "lift": 1}
var lines := []
func say(s: String) -> void: print(s); lines.append(s)
func set_down(p: Vector3, yaw: float, up: Vector3) -> void: var t: Truck = main.truck; t.global_position = p; main.world.solid_near(true); t.place(p, yaw, up)
func run(what: String) -> void:
	await wait(5); main.menu._go(); bot.active = true; main.settings.fuel = false; main.jobs.quiet = true; var S: SideTrails = main.side
	if not main.world is BigWorld or S.list.is_empty(): print("CHECK FAIL no trails in ", World.map_folder); print("BIGTRAILS DONE 1 failed"); get_tree().quit(1); return
	if what == "check": await check()
	elif what == "all": await check(); await drive()
	elif what == "drive": await drive()
	else: await pictures(what)
	if bot.arg("out") != "" and what in ["drive", "all"]: FileAccess.open(bot.arg("out"), FileAccess.WRITE).store_string("\n".join(lines) + "\n")
	print("BIGTRAILS DONE ", fails, " failed"); get_tree().quit(int(fails > 0))
func _wanted(a: Dictionary) -> bool: var o: String = bot.arg("only"); return o == "" or a.name in o.split(",") or str(a.get("id", "")) in o.split(",")
func drive() -> void:
	var S: SideTrails = main.side; var a := int(bot.arg("from")) if bot.arg("from") != "" else 0; var b := int(bot.arg("to")) if bot.arg("to") != "" else S.list.size(); var id: String = bot.arg("truck") if bot.arg("truck") != "" else "ridgeback"; var n := 0; var clean := 0; var made := 0
	for i in range(a, mini(b, S.list.size())):
		if not _wanted(S.list[i]): continue
		var stars := int(S.list[i].stars)
		for back in [false, true]:
			use(id, {} if stars < 3 or bot.arg("stock") != "" else TIRED if stars == 3 else BUILT); main.obstacles.scatter_logs(5); var r := await ride(i, back); n += 1; clean += int(r.helps.is_empty()); made += int(r.done)
			say("RIDE %-24s %s %-7s %s %4.0f s  tries again %d  helps %d  damage %.2f  leans up to %d degrees, %d s on rocks and logs" % [S.list[i].name, "back   " if back else "forward", SideTrails.GRADE[stars], "ok " if r.done else "NOT", r.time, r.again, r.helps.size(), r.hurt, r.lean, r.on])
			for h in r.helps: var k: int = r.of - 1 - h[0] if back else h[0]; say("HELP %s %.1f %s %s near %s" % [S.list[i].id, k * 2.0, "back" if back else "forward", h[1], _thing(S.list[i], k * 2.0)])
	ok("every trail can be driven to its end", made == n, "%d of %d rides, %d without any help" % [made, n, clean])
func _thing(a: Dictionary, s: float) -> String:
	for q in a.get("things", []): if absf(q[1] - s) < q[2] + 7.0: return "%s at %d m" % [q[0], q[1]]
	return "nothing"
## The careful driver of side_test.gd, on ground that only becomes solid near the truck.
func ride(i: int, back := false, _most := 0) -> Dictionary:
	var S: SideTrails = main.side; var n: int = S.list[i].pts.size(); var t: Truck = main.truck; var at := func(k: int) -> Vector3: return S.point(i, n - 1 - k if back else k)
	idle(); t.damage = 0.0; t.mode = 2; t.locked = t.level("lockers") > 0; var a: Vector3 = at.call(1); var b: Vector3 = at.call(4); set_down(Vector3(a.x, a.y + 1.2, a.z), atan2(-(b.x - a.x), -(b.z - a.z)), main.world.normal(a.x, a.z)); await wait(90)
	var k := 2; var time := 0.0; var stuck := 0.0; var last := t.global_position; var helps := []; var over := 0.0; var push := 0.0; var retreat := 0.0; var again := 0; var dt := 1.0 / 120.0; var lean := 1.0; var on := 0
	while k < n - 1 and time < 1500.0:
		var p := t.global_position
		while k < n - 1 and Vector2(at.call(k).x - p.x, at.call(k).z - p.z).length() < 4.6: k += 1
		var g: Vector3 = at.call(k); var loc := t.global_transform.affine_inverse() * g; var v := t.speed(); var bend: float = 1.0 - (at.call(k + 3) - at.call(k)).normalized().dot((at.call(k) - at.call(k - 3)).normalized()); var rise: float = (at.call(k + 2).y - at.call(k - 2).y) / 8.0
		var want: float = (3.4 + clampf(rise * 5.0, 0.0, 2.2) + push) / (1.0 + bend * 6.0)
		if main.obstacles.rough(t): want = minf(want, 2.3 + clampf(rise * 6.0, 0.0, 2.4) + push)
		if retreat > 0.0:      # back up a little and try again with more speed
			retreat -= dt; t.steer_in = 0.0; t.throttle = 0.0; t.brake = 0.6
			if retreat <= 0.0: push = minf(push + 1.1, 3.4); stuck = 0.0; last = p
		else:
			t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.4, -1, 1); t.throttle = clampf((want - v) * 0.6 + 0.15 + maxf(rise, 0.0) * 0.5, 0.0, 1.0) if v < want else 0.0; t.brake = clampf((v - want - 0.6) * 0.5, 0.0, 0.8) if v > 1.0 else 0.0
			stuck += dt
			if p.distance_to(last) > 2.0: last = p; stuck = 0.0; push = maxf(0.0, push - 0.12)
			if stuck > 4.0: retreat = 1.6; over += 1.0; again += 1
		if over >= 4.0 or t.global_basis.y.y < 0.25 and t.linear_velocity.length() < 0.5 or p.y < g.y - 30.0:
			helps.append([k, "fell" if p.y < g.y - 30.0 else "rolled" if t.global_basis.y.y < 0.4 else "stuck"]); over = 0.0; push = 0.0; retreat = 0.0; stuck = 0.0; k = mini(k + 4, n - 1); var q: Vector3 = at.call(k - 1); var q2: Vector3 = at.call(k + 2) if k < n - 2 else q + (q - at.call(k - 4)); t.damage = 0.0; set_down(q + Vector3.UP * 1.3, atan2(-(q2.x - q.x), -(q2.z - q.z)), main.world.normal(q.x, q.z)); last = q; await wait(60)
		await get_tree().physics_frame; time += dt; lean = minf(lean, t.global_basis.y.y); on += int(t.wheels.any(func(w): return w.kind != ""))
	idle(); return {"lean": rad_to_deg(acos(clampf(lean, -1.0, 1.0))), "on": on * dt, "done": k >= n - 1, "time": time, "helps": helps, "hurt": t.damage, "where": k, "of": n, "again": again}
func check() -> void:
	var S: SideTrails = main.side; var w: BigWorld = main.world; var O: Obstacles = main.obstacles; ok("the trails are in the game", S.list.size() > 0, "%d, %.1f km, %d rocks, %d logs, %d tires, %d squares of mud, start %.1f s" % [S.list.size(), range(S.list.size()).reduce(func(s, i): return s + S.length(i), 0.0) / 1000.0, O.data.rocks.size(), O.data.fixed.size(), O.data.tires.size(), w.mud.blocks.size(), Time.get_ticks_msec() / 1000.0])
	var names := {}; var worst := 0.0; var trees := 0; var decks := 0
	for i in S.list.size():
		var a: Dictionary = S.list[i]; names[a.name] = true; var spans: Array = a.things.filter(func(q): return q[0] == "deck")
		for k in a.pts.size():
			var p := S.point(i, k)
			if spans.any(func(q): return absf(q[1] - k * 2.0) < q[2] + 3.0): decks += 1; continue
			worst = maxf(worst, absf(p.y - w.height(p.x, p.z)))
			for q in w.trees_in(p.x - 2.0, p.z - 2.0, 4.0): trees += int(Vector2(q[0] - p.x, q[2] - p.z).length() < 1.72 + 0.24 * q[3])
	ok("every one has its own name", names.size() == S.list.size()); ok("they lie on the ground", worst < 0.06, "%.3f m, %d points on bridges" % [worst, decks]); ok("no tree stands in the way", trees == 0, "%d" % trees)
	var dry := []; var thin := 0; var many := 0
	for i in S.list.size():
		for q in S.list[i].things:
			var p := S.point(i, int(q[1] / 2.0)); p.y = w.height(p.x, p.z)
			if q[0] in ["mudhole", "splash", "tirepit"]: many += 1; if w.water_depth(p + Vector3.UP * w.mud.thick(p.x, p.z)) < 0.05: dry.append(S.list[i].name)
			if q[0] in ["mud", "mudhole", "splash", "logtrap", "bridge", "tirepit"]: many += 1; thin += int(w.mud.hole(p.x, p.z) < 0.05)
	ok("mud and water are where the plan says", dry.is_empty() and thin == 0, "%d looked at, %d thin, dry %s" % [many, thin, dry])
	# nothing solid closes the way: a ball the size of a gap goes along every trail at bonnet height
	var shut := []; var ball := SphereShape3D.new(); ball.radius = 0.75; var space := w.get_world_3d().direct_space_state
	for i in S.list.size():
		for k in range(2, S.list[i].pts.size() - 2):
			if S.list[i].things.any(func(e): return e[0] == "tirepit" and absf(e[1] - k * 2.0) < e[2] + 2.0): continue      # loose tires lie on heaps in there
			var p := S.point(i, k); var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.transform.origin = p + Vector3.UP * (1.75 + w.mud.thick(p.x, p.z)); q.collision_mask = 1; if not space.intersect_shape(q, 1).is_empty(): shut.append("%s %d m" % [S.list[i].name, k * 2])
	ok("nothing tall stands in the middle", shut.is_empty(), str(shut)); var i := 0
	for q in S.list.size(): if S.length(q) < S.length(i): i = q
	main.save.sides = {}; main.save.ways = {}
	for q in S.list.size(): print("PAY %s %d %d" % [S.list[q].id, Pay.sum(S.par(q) * S.part(q, 1), int(S.list[q].stars), [], 2, 1.0, S.first(q, 1)), Pay.sum(S.par(q) * S.part(q, -1), int(S.list[q].stars), [], 2, 1.0, S.first(q, -1))])      # the report of the tool has to say the same
	var m0: int = main.save.money; var promise := S.worth(i); var n: int = S.list[i].pts.size()
	for k in range(0, n, 3): var p := S.point(i, k); var q := S.point(i, k + 1) - S.point(i, k - 1); set_down(p + Vector3.UP * 0.9, atan2(-q.x, -q.z), w.normal(p.x, p.z)); await wait(14)
	await wait(20); ok("riding one pays what it promised", S.done(i) == 1 and int(main.save.money) - m0 == promise, "%s  $%d of $%d" % [S.list[i].name, int(main.save.money) - m0, promise])
func pictures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); var S: SideTrails = main.side; var w: BigWorld = main.world; main.hour = 10.5; main.hud.visible = false; main.hud.set_process(false); main.set_process(false); var c: Camera3D = main.cam; var done := {}; use("ridgeback", BUILT); var t: Truck = main.truck
	for i in S.list.size():
		if not _wanted(S.list[i]): continue
		for q in S.list[i].things:
			if done.get(q[0], 0) >= (int(bot.arg("each")) if bot.arg("each") != "" else 1) or bot.arg("kind") != "" and not q[0] in bot.arg("kind").split(","): continue
			done[q[0]] = done.get(q[0], 0) + 1; var k := clampi(int(q[1] / 2.0), 6, S.list[i].pts.size() - 6); var m := S.point(i, k); var f := (S.point(i, k + 2) - S.point(i, k - 2)); f.y = 0.0; f = f.normalized(); var r := f.cross(Vector3.UP); var j := clampi(k - 2 - int(q[2] / 2.0), 1, k); var p := S.point(i, j)
			set_down(p + Vector3.UP * 1.0, atan2(-f.x, -f.z), w.normal(p.x, p.z)); t.handbrake = true; await wait(40); w.tree_mat.set_shader_parameter("target", m)
			for shot in 2:
				if shot == 1: t.handbrake = false; t.mode = 2; t.locked = true; var u := 0; while (t.global_position - m).dot(f) < -0.5 and u < 1500: var loc := t.global_transform.affine_inverse() * (m + f * 3.0); t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.0, -1, 1); t.throttle = clampf((1.8 - t.speed()) * 0.7 + 0.3, 0, 1); await get_tree().physics_frame; u += 1
				var from := m - f * (3.0 if shot == 0 else 6.5) + r * (6.0 if shot == 0 else 4.0); from.y = maxf(from.y, maxf(w.height(from.x, from.z), m.y)) + (4.2 if shot == 0 else 1.7); c.global_position = from; c.look_at(m + Vector3.UP * 0.2); w.settle(from); idle(); t.handbrake = true
				for e in 60: main.obstacles._dress(2.0); await get_tree().process_frame      # logs get their looks a few at a time
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%d_%s.png" % [dir, q[0], done[q[0]], "ab"[shot]])
			print("picture ", q[0], "  ", S.list[i].name, " at ", q[1])
