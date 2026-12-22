class_name SideTest
extends Node
## Checks for the side trails. test_driver.gd starts these: -- --side   how steep each truck climbs: -- --side --only=steep
const SKY := 400.0
var main
var bot: TestDriver
var fails := 0
func ok(nm: String, good: bool, note := "") -> void: fails += int(not good); print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
func wait(n: int) -> void:
	for k in n: await get_tree().physics_frame
func idle() -> void: var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false; t.winching = false
func use(id: String, up: Dictionary) -> void: main.save.truck = id; main.save.up[id] = up; main.truck.damage = 0.0; main.respawn_truck(true); idle()
const BUILT := {"engine": 2, "tires": 2, "lift": 2, "lockers": 1, "winch": 1}
func solo() -> void:
	await wait(5); main.menu._go(); bot.active = true; main.settings.fuel = false; main.jobs.quiet = true
	var only: String = bot.arg("only")
	if only == "steep": await steep()
	elif only == "drive": await drive_all()
	else: await rules()
	print("SIDE DONE ", fails, " failed"); get_tree().quit(int(fails > 0))
func steep() -> void:
	for id in Truck.TRUCKS:
		for up in [{}, BUILT]:
			var line := ""
			for deg in [20, 24, 28, 32, 36, 40]:
				use(id, up); var b := StaticBody3D.new(); b.collision_layer = 1
				for q in [[Vector3(30, 2, 40), Vector3(0, -1, 20), 0.0], [Vector3(30, 2, 60), Vector3(0, sin(deg_to_rad(deg)) * 30 - cos(deg_to_rad(deg)), -cos(deg_to_rad(deg)) * 30 - sin(deg_to_rad(deg))), deg_to_rad(deg)]]:
					var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = q[0]; c.shape = s; c.position = q[1]; c.rotation.x = q[2]; b.add_child(c)
				b.position.y = SKY; add_child(b); var t: Truck = main.truck; t.mode = 2; t.locked = not up.is_empty(); t.place(Vector3(0, SKY + 0.9, 12), 0.0); await wait(100); var time := 0.0
				while time < 25.0 and t.global_position.y < SKY + sin(deg_to_rad(deg)) * 40: t.throttle = clampf((3.5 - t.speed()) * 0.9 + 0.3, 0.0, 1.0); await get_tree().physics_frame; time += 1.0 / 120.0
				line += "%d:%s " % [deg, "%.0fs" % time if time < 25.0 else "no(%.0fm)" % (t.global_position.y - SKY)]; b.queue_free(); await wait(2)
			print("STEEP %-12s %-6s %s" % [id, "stock" if up.is_empty() else "built", line])

## Drive one from end to end like a careful person would. Returns {done, time, helps, hurt, where}.
func ride(i: int, back := false, most := 0) -> Dictionary:
	var S: SideTrails = main.side; var n: int = S.list[i].pts.size(); var t: Truck = main.truck; var at := func(k: int) -> Vector3: return S.point(i, n - 1 - k if back else k)
	idle(); t.damage = 0.0; t.mode = 2; t.locked = t.level("lockers") > 0; var a: Vector3 = at.call(1); var b: Vector3 = at.call(4); t.place(Vector3(a.x, main.world.height(a.x, a.z) + 1.2, a.z), atan2(-(b.x - a.x), -(b.z - a.z)), main.world.normal(a.x, a.z)); await wait(90)
	var k := 2; var time := 0.0; var stuck := 0.0; var last := t.global_position; var helps := []; var over := 0.0; var push := 0.0; var retreat := 0.0; var again := 0
	while k < n - 1 and time < 900.0:
		var p := t.global_position; var dt := 1.0 / 120.0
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
		if over >= 4.0 or t.global_basis.y.y < 0.25 and t.linear_velocity.length() < 0.5:
			helps.append([k, "roll" if t.global_basis.y.y < 0.4 else "stuck"]); over = 0.0; push = 0.0; retreat = 0.0; stuck = 0.0
			if most > 0 and helps.size() >= most: return {"done": false, "time": time, "helps": helps, "hurt": t.damage, "where": k, "of": n, "again": again}
			k = mini(k + 4, n - 1); var q: Vector3 = at.call(k - 1); var q2: Vector3 = at.call(k + 2); t.place(q + Vector3.UP * 1.3, atan2(-(q2.x - q.x), -(q2.z - q.z)), main.world.normal(q.x, q.z)); last = q; await wait(60)
		await get_tree().physics_frame; time += dt
	idle(); return {"done": k >= n - 1, "time": time, "helps": helps, "hurt": t.damage, "where": k, "of": n, "again": again}
## Every side trail, in the truck it is meant for: -- --side --only=drive [--from=0 --to=44] [--truck=xj] [--back] [--stock]
func drive_all() -> void:
	var S: SideTrails = main.side; var a := int(bot.arg("from")) if bot.arg("from") != "" else 0; var b := int(bot.arg("to")) if bot.arg("to") != "" else S.list.size(); var id: String = bot.arg("truck") if bot.arg("truck") != "" else "ridgeback"
	for i in range(a, mini(b, S.list.size())):
		var stars := int(S.list[i].stars); use(id, BUILT if stars == 4 and bot.arg("stock") == "" else {}); var r := await ride(i, bot.arg("back") != "")
		print("RIDE %2d %-20s %d %s %4.0f s  tries again %d  helps %d  damage %.2f  %s" % [i, S.list[i].name, stars, "ok " if r.done else "NOT", r.time, r.again, r.helps.size(), r.hurt, str(r.helps) if r.helps.size() > 0 else ""])
## The bookkeeping, quickly.
func rules() -> void:
	var S: SideTrails = main.side; var t: Truck = main.truck; ok("side trails are there", S.list.size() >= 30, "%d, %.1f km" % [S.list.size(), range(S.list.size()).reduce(func(s, i): return s + S.length(i), 0.0) / 1000.0])
	var names := {}; for a in S.list: names[a.name] = true
	ok("every one has its own name", names.size() == S.list.size()); var gaps := 0; var worst := 0.0
	for i in S.list.size():
		for k in range(1, S.list[i].pts.size()): var p := S.point(i, k); worst = maxf(worst, absf(p.y - main.world.height(p.x, p.z))); gaps += int(p.distance_to(S.point(i, k - 1)) > 3.6)
	ok("they lie on the ground without gaps", gaps == 0 and worst < 0.1, "%d gaps, %.3f m" % [gaps, worst])
	var trees := 0; var w: World = main.world
	for q in range(0, w.trees.size(), 5): var u := S.under(Vector3(w.trees[q], w.trees[q + 1], w.trees[q + 2])); for e in u: var p := S.point(e, u[e]); trees += int(Vector2(p.x - w.trees[q], p.z - w.trees[q + 2]).length() < 1.6)
	ok("no tree stands in the way", trees == 0, "%d" % trees)
	var i := S.list.size() - 1; for q in S.list.size(): if S.length(q) < S.length(i): i = q
	main.save.sides = {}; var m0: int = main.save.money; var hop := func(i: int, from: int, to: int, by: int) -> void:
		for k in range(from, to, by): var p := S.point(i, k); var q := S.point(i, k + 1) - S.point(i, k - 1); t.place(p + Vector3.UP * 0.9, atan2(-q.x, -q.z), main.world.normal(p.x, p.z)); await wait(14)
	var n: int = S.list[i].pts.size(); var promise := S.worth(i); await hop.call(i, 18, n, 3); ok("skipping the start does not count", S.done(i) == 0, "%.2f" % S.share())
	t.place(Vector3(main.world.data.camp[0], main.world.data.camp[1] + 1, main.world.data.camp[2] + 10), 0.0); await wait(120 * 27); ok("driving off forgets it", not S.runs.has(i)); promise = S.worth(i)
	await hop.call(i, 0, n, 3); await wait(20); ok("end to end pays once, as promised", S.done(i) == 1 and int(main.save.money) - m0 == promise and promise > 100, "%s  $%d of $%d" % [S.list[i].name, int(main.save.money) - m0, promise])
	m0 = main.save.money; await wait(120 * 5); await hop.call(i, n - 1, -1, -3); await wait(20); ok("and back again pays less", S.done(i) == 2 and int(main.save.money) - m0 > 0 and int(main.save.money) - m0 < promise, "$%d" % (int(main.save.money) - m0))
	main.jobs.board.clear(); var L: JobType = main.jobs.logic.side; var rng := RandomNumberGenerator.new(); var made := 0; for q in 20: rng.seed = q; made += int(not main.jobs.offer("side", t.global_position, 130.0, 900.0, rng).is_empty())
	ok("objectives send you to them", made > 14, "%d of 20" % made); rng.seed = 3; var j: Dictionary = main.jobs.offer("side", t.global_position, 130.0, 900.0, rng); main.jobs.add(j); i = S.find(j.dest); n = S.list[i].pts.size(); main.save.sides = {j.dest: 1}; m0 = main.save.earned; var say: int = main.jobs.quote(j); await wait(120 * 5); await hop.call(i, 0, n, 3); await wait(150)
	ok("riding it finishes the objective", main.jobs.job(j.id).is_empty() or main.jobs.job(j.id).done, "%s  %s %s" % [L.title(j), str(main.save.sides), str(S.share(i))]); ok("and pays for it once", int(main.save.earned) - m0 == say, "$%d of $%d" % [int(main.save.earned) - m0, say])

## Pictures: -- --sidepics=FOLDER [--list=12,40] (needs a window)
func pictures(dir: String) -> void:
	await wait(5); main.menu._go(); bot.active = true; main.jobs.quiet = true; main.jobs.board.clear(); main.hour = 10.5; var S: SideTrails = main.side; var t: Truck = main.truck; use("ridgeback", BUILT); t = main.truck
	var snap := func(nm: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png")
	var things = JSON.parse_string(FileAccess.get_file_as_string("/tmp/side_things.json")); var want := {}
	for a in things:
		var i := S.find(a.name)
		for q in a.things: if not want.has(q[0]) or int(S.list[i].stars) > int(S.list[want[q[0]][0]].stars): want[q[0]] = [i, int(q[1] / 2.0)]
	want["sign"] = [3, 1]; var top := 0; var steep := [0, 5]
	for i in S.list.size():
		for k in range(8, S.list[i].pts.size() - 8): var g := absf(S.point(i, k + 4).y - S.point(i, k - 4).y); if g > top and S.list[i].kind == "climb": top = g; steep = [i, k]
		for m in S.list[i].mud: if not want.has("mud") or m[2] > want.mud[2]: want["mud"] = [i, int((m[0] + m[1]) / 4.0), m[2]]
	want["steep"] = steep
	for nm in want:
		if bot.arg("only") != "" and not nm in bot.arg("only").split(","): continue
		var i: int = want[nm][0]; var k: int = maxi(want[nm][1] - 3, 1); var up := 1 if S.point(i, k + 6).y >= S.point(i, k).y or nm == "sign" else -1; k = want[nm][1] - 3 * up if nm != "sign" else 1; var p := S.point(i, k); var q := S.point(i, k + 2 * up) - p
		t.place(p + Vector3.UP * 1.0, atan2(-q.x, -q.z), main.world.normal(p.x, p.z)); t.handbrake = true; main.cam_yaw = 0.0; main.cam_pitch = 0.0; await wait(170); await snap.call(nm + "_play")
		var b := q.normalized(); main.set_process(false); var c: Camera3D = main.cam; var o := t.global_position - b * 9.0 + b.cross(Vector3.UP) * 5.0; o.y = maxf(o.y, main.world.height(o.x, o.z)) + 6.0; c.global_position = o; c.look_at(t.global_position + b * 6.0); main.hud.visible = false; await wait(6); await snap.call(nm + "_wide"); main.set_process(true); print(nm, " ", S.list[i].name)
	if bot.arg("only") == "" or "map" in bot.arg("only"): main.save.sides = {S.list[0].name: 1, S.list[9].name: 3, S.list[30].name: 1}; main.menu.show_map() if main.menu.has_method("show_map") else null; await wait(20); await snap.call("map"); main.menu.back(); main.menu.log_page = 4; main.menu.show_log(); await wait(20); await snap.call("logbook")
	get_tree().quit()
