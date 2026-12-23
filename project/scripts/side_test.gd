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
	if only == "pitout": await pitout(); get_tree().quit(); return
	if only == "steep": await steep()
	elif only == "drive": await drive_all()
	elif only == "pits": await pits()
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
	main.save.sides = {}; main.save.ways = {}; var m0: int = main.save.money; var hop := func(i: int, from: int, to: int, by: int) -> void:
		for k in range(from, to, by): var p := S.point(i, k); var q := S.point(i, k + 1) - S.point(i, k - 1); t.place(p + Vector3.UP * 0.9, atan2(-q.x, -q.z), main.world.normal(p.x, p.z)); await wait(14)
	var n: int = S.list[i].pts.size(); var promise := S.worth(i); await hop.call(i, 18, n, 3); ok("skipping the start does not count", S.done(i) == 0, "%.2f" % S.share())
	t.place(Vector3(main.world.data.camp[0], main.world.data.camp[1] + 1, main.world.data.camp[2] + 10), 0.0); await wait(120 * 27); ok("driving off forgets it", not S.runs.has(i)); promise = S.worth(i)
	await hop.call(i, 0, n, 3); await wait(20); ok("end to end pays once, as promised", S.done(i) == 1 and int(main.save.money) - m0 == promise and promise > 100, "%s  $%d of $%d" % [S.list[i].name, int(main.save.money) - m0, promise])
	ok("one way is not done yet", S.count() == 0 and not S.both(i) and S.times(i, 1) == 1 and S.times(i, -1) == 0, S.left(i)); var back_ := S.worth(i, -1); m0 = main.save.money; await wait(120 * 5); await hop.call(i, n - 1, -1, -3); await wait(20); ok("and back again is the other way, with its own pay", S.done(i) == 2 and S.both(i) and S.count() == 1 and int(main.save.money) - m0 == back_, "$%d of $%d, %s" % [int(main.save.money) - m0, back_, str(S.ways(i))])
	m0 = main.save.money; await wait(120 * 5); await hop.call(i, 0, n, 3); await wait(20); ok("the same way again pays much less", S.done(i) == 3 and int(main.save.money) - m0 > 0 and int(main.save.money) - m0 < promise, "$%d" % (int(main.save.money) - m0))
	main.save.ways = {}; ok("a ride from before counts as the harder way", S.times(i, 1 if S.ways(i)[0] >= S.ways(i)[1] else -1) == 3 and not S.both(i))
	main.jobs.board.clear(); var L: JobType = main.jobs.logic.side; var rng := RandomNumberGenerator.new(); var made := 0; for q in 20: rng.seed = q; made += int(not main.jobs.offer("side", t.global_position, 130.0, 900.0, rng).is_empty())
	ok("objectives send you to them", made > 14, "%d of 20" % made); rng.seed = 3; var j: Dictionary = main.jobs.offer("side", t.global_position, 130.0, 900.0, rng); main.jobs.add(j); i = S.find(j.dest); n = S.list[i].pts.size(); main.save.sides = {j.dest: 2}; main.save.ways = {j.dest: {"on": 1, "back": 1}}; m0 = main.save.earned; var say: int = main.jobs.quote(j); await wait(120 * 5); await hop.call(i, 0, n, 3); await wait(150)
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
	if bot.arg("only") == "yard":
		var Y: Dictionary = main.world.data.yard; var way := Vector3(Y.way[0], 0, Y.way[1]); var sd := Vector3(Y.side[0], 0, Y.side[1]); var c := Vector3(Y.pos[0], Y.pos[1], Y.pos[2]); main.set_process(false); var cm: Camera3D = main.cam; main.hud.visible = false
		var see := func(nm: String, from: Vector3, to: Vector3) -> void: from.y = maxf(from.y, main.world.height(from.x, from.z) + 0.8); cm.global_position = from; cm.look_at(to); main.world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0)); await wait(8); await snap.call(nm)
		await see.call("yard_all", c - way * 27 + Vector3.UP * 12 + sd * 6, c)
		for k in Y.lanes.size():
			var m: Vector3 = c + sd * ((k - (Y.lanes.size() - 1) / 2.0) * float(Y.apart)); var p: Vector3 = m - way * 7.0; t.place(Vector3(p.x, main.world.height(p.x, p.z) + 1.3, p.z), atan2(-way.x, -way.z)); await wait(60); t.mode = 2; t.locked = true; var n := 0
			while (t.global_position - m).dot(way) < -0.6 and n < 1400: t.throttle = clampf((1.6 - t.speed()) * 0.7 + 0.25, 0, 1); await get_tree().physics_frame; n += 1
			await see.call("yard_%d" % k, t.global_position + way * 5.6 - sd * 4.2 + Vector3.UP * 1.9, t.global_position - Vector3.UP * 0.5); await see.call("yard_%d_low" % k, t.global_position + way * 2.4 - sd * 2.9 + Vector3.UP * 0.4, t.global_position + way * 1.4 - Vector3.UP * 0.6); t.throttle = 0.0
		get_tree().quit(); return
	if bot.arg("pit") != "":      # --pit="Tailbone,Hog Wallow": a tire pit empty and with a truck in it
		for i in S.list.size():
			if not str(S.list[i].name) in bot.arg("pit").split(","): continue
			for z in S.list[i].pits:
				if z[0] != "tirepit": continue
				var a := S.point(i, int(z[1] / 2.0) - 1); var b := S.point(i, int(z[1] / 2.0) + 1); var m := (a + b) * 0.5; var f := ((b - a) * Vector3(1, 0, 1)).normalized(); var r := f.cross(Vector3.UP); main.set_process(false); main.hud.visible = false; var cm: Camera3D = main.cam; main.world.tree_mat.set_shader_parameter("target", m)
				t.place(m - f * 40.0 + Vector3.UP * 3.0, 0.0); cm.global_position = m - f * 9.0 + Vector3.UP * 5.5 + r * 2.0; cm.look_at(m); await wait(12); await snap.call("pit_%d_a" % i)
				t.place(m + Vector3.UP * 1.6, atan2(-f.x, -f.z)); await wait(150); cm.global_position = m + f * 7.5 + Vector3.UP * 3.2 - r * 3.0; cm.look_at(m); await wait(6); await snap.call("pit_%d_b" % i)
		get_tree().quit(); return
	for nm in want:
		if bot.arg("only") != "" and not nm in bot.arg("only").split(","): continue
		var i: int = want[nm][0]; var k: int = maxi(want[nm][1] - 3, 1); var up := 1 if S.point(i, k + 6).y >= S.point(i, k).y or nm == "sign" else -1; k = want[nm][1] - 3 * up if nm != "sign" else 1; var p := S.point(i, k); var q := S.point(i, k + 2 * up) - p
		t.place(p + Vector3.UP * 1.0, atan2(-q.x, -q.z), main.world.normal(p.x, p.z)); t.handbrake = true; main.cam_yaw = 0.0; main.cam_pitch = 0.0; await wait(170); await snap.call(nm + "_play")
		var b := q.normalized(); main.set_process(false); var c: Camera3D = main.cam; var o := t.global_position - b * 9.0 + b.cross(Vector3.UP) * 5.0; o.y = maxf(o.y, main.world.height(o.x, o.z)) + 6.0; c.global_position = o; c.look_at(t.global_position + b * 6.0); main.hud.visible = false; await wait(6); await snap.call(nm + "_wide"); main.set_process(true); print(nm, " ", S.list[i].name)
	if bot.arg("only") == "" or "map" in bot.arg("only"): main.save.sides = {S.list[0].name: 1, S.list[9].name: 3, S.list[30].name: 1}; main.menu.show_map() if main.menu.has_method("show_map") else null; await wait(20); await snap.call("map"); main.menu.back(); main.menu.log_page = 4; main.menu.show_log(); await wait(20); await snap.call("logbook")
	get_tree().quit()

## The proving ground, lane by lane, and what soft tires do: -- --side --only=pits
func lane(k: int, up: Dictionary, id := "ridgeback") -> Dictionary:
	var Y: Dictionary = main.world.data.yard; var way := Vector3(Y.way[0], 0, Y.way[1]); var c: Vector3 = Vector3(Y.pos[0], Y.pos[1], Y.pos[2]) + Vector3(Y.side[0], 0, Y.side[1]) * ((k - (Y.lanes.size() - 1) / 2.0) * float(Y.apart))
	use(id, up); var t: Truck = main.truck; var a: Vector3 = c - way * 14.5; t.place(Vector3(a.x, main.world.height(a.x, a.z) + 1.1, a.z), atan2(-way.x, -way.z)); await wait(100); t.mode = 2; t.locked = not up.is_empty(); var time := 0.0; var deep := 0.0; var lean := 1.0; var hop := 0.0; var bad := 0.0; var back := 0.0; var push := 0.0; var last := -99.0; var stuck := 0.0; var tries := 0; var side_ := 0.0
	while time < 60.0 and (t.global_position - c).dot(way) < 13.5:
		var at: float = (t.global_position - c).dot(way); var g: Vector3 = c + way * (at + 5.0); var loc: Vector3 = t.global_transform.affine_inverse() * g; var want := 2.0 + push; var v := t.speed()
		if back > 0.0: back -= 1.0 / 120.0; t.throttle = 0.0; t.brake = 0.7; t.steer_in = 0.0
		else:
			t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1); t.brake = 0.0; t.throttle = clampf((want - v) * 0.7 + 0.2, 0.0, 1.0) if v < want else 0.0; stuck += 1.0 / 120.0
			if at > last + 0.6: last = at; stuck = 0.0
			if stuck > 3.5: stuck = 0.0; tries += 1; push += 1.2; back = 1.3; last = at - 1.5
		await get_tree().physics_frame; time += 1.0 / 120.0; lean = minf(lean, t.global_basis.y.y); hop = maxf(hop, t.linear_velocity.y); bad = maxf(bad, t.linear_velocity.length()); side_ = maxf(side_, absf((t.global_position - c).dot(Vector3(Y.side[0], 0, Y.side[1]))))
		for w in t.wheels: deep = maxf(deep, w.give)
	idle(); return {"done": time < 60.0, "time": time, "deep": deep, "lean": lean, "hop": hop, "fast": bad, "tries": tries, "hurt": t.damage, "off": side_}
func pits() -> void:
	var t: Truck = main.truck; var S: SoftTires = main.obstacles.tires; ok("tires are out there", S.tires.size() > 300, "%d" % S.tires.size())
	# squash one: sinks, holds still, springs back
	var floor_ := StaticBody3D.new(); var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(60, 2, 60); c.shape = b; c.position.y = SKY - 1; floor_.add_child(c); add_child(floor_)
	for kd in S.kinds:
		if kd in ["car", "mudder"]: continue      # too small to park on: a truck rolls off
		use("ridgeback", {}); t = main.truck; var lying := []
		for q in t.wheels: lying.append(S.add(kd, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(q.hard.x + 0.5 * S.kinds[kd].radius * signf(q.hard.x), SKY + S.kinds[kd].width * 0.5, q.hard.z))))
		t.place(Vector3(0, SKY + S.kinds[kd].width + 0.9, 0), 0.0); t.handbrake = true; await wait(360); var sum := 0.0; var on := 0
		for w in t.wheels: sum += w.give / 4.0; on += int(w.soft != null)
		var p := t.global_position; await wait(240); ok("%s tires squash under a parked truck, and it sits still" % kd, on == 4 and sum > 0.04 and sum < S.kinds[kd].width and p.distance_to(t.global_position) < 0.06, "%d wheels on, %.2f m in, crept %.3f m, truck at %.2f" % [on, sum, p.distance_to(t.global_position), t.global_position.y - SKY])
		for l in lying: l.at.origin.y -= 500.0; l.node.visible = false
		for l in S.get_children(): if l is StaticBody3D and l.position.y > SKY - 10 and l.position.y < SKY + 10: l.queue_free()
		await wait(3)
	var Y: Dictionary = main.world.data.yard
	for k in Y.lanes.size():
		for who in [["ridgeback", {}], ["ridgeback", BUILT], ["yj", BUILT]]:
			var r := await lane(k, who[1], who[0]); print("LANE %-8s %-10s %s  %s %4.1f s  tries %d  sank %.2f  lean %.2f  hop %.1f  fastest %.1f  damage %.2f  off %.1f" % [Y.lanes[k], who[0], "stock" if who[1].is_empty() else "built", "through" if r.done else "STUCK  ", r.time, r.tries, r.deep, r.lean, r.hop, r.fast, r.hurt, r.off])
			if not who[1].is_empty() and who[0] == "ridgeback": ok("a built K10 gets through: %s" % Y.lanes[k], r.done and r.lean > 0.3)
			ok("nothing throws the truck", r.fast < 9.0 and r.hop < 4.5, "%.1f m/s" % r.fast)

## A short film of the game: -- --film (needs a window, use it with --write-movie)
func film() -> void:
	await wait(5); main.menu._go(); bot.active = true; main.jobs.quiet = true; main.jobs.board.clear(); main.hour = 10.0; main.hud.visible = false; main.hud.modulate.a = 0.0; main.settings.fuel = false; main.world.weather.rain(0.0, true)
	var S: SideTrails = main.side; var Y: Dictionary = main.world.data.yard; var way := Vector3(Y.way[0], 0, Y.way[1]); var sd := Vector3(Y.side[0], 0, Y.side[1]); var c := Vector3(Y.pos[0], Y.pos[1], Y.pos[2]); var shots := []
	for k in [0, 1, 2]: var m: Vector3 = c + sd * ((k - 2.0) * float(Y.apart)); shots.append({"truck": ["ridgeback", "xj", "yj"][k], "path": range(-9, 16).map(func(q): return m + way * float(q)), "from": 6, "secs": 4.5, "side": 1.0 if k != 1 else -1.0, "low": k == 0, "speed": 1.9})
	for q in [["Pucker Hill", "ridgeback", 0.06, 5.0, 2.6], ["Heartbreak Hill", "yj", 0.42, 4.5, 3.4], ["Sky Ladder", "xj", 0.5, 4.5, 2.8], ["Knuckle Buster", "ridgeback", 0.3, 4.5, 3.0]]:
		var i := S.find(q[0]); var n: int = S.list[i].pts.size(); var up := S.point(i, n - 1).y > S.point(i, 0).y; var pts := range(n).map(func(k): return S.point(i, k if up else n - 1 - k)); shots.append({"truck": q[1], "path": pts, "from": int(n * q[2]) + 6, "secs": q[3], "side": 1.0, "low": false, "speed": q[4]})
	for s in shots:
		use(s.truck, BUILT); var t: Truck = main.truck; var P: Array = s.path; var k: int = s.from - 4; var a: Vector3 = P[maxi(k - 1, 0)]; var b: Vector3 = P[k + 2]; t.place(Vector3(a.x, main.world.height(a.x, a.z) + 1.1, a.z), atan2(-(b.x - a.x), -(b.z - a.z)), main.world.normal(a.x, a.z)); t.mode = 2; t.locked = true
		main.set_process(false); var cam: Camera3D = main.cam; var eye := Vector3.INF; var time := 0.0
		while time < s.secs + 0.9:
			var p := t.global_position
			while k < P.size() - 2 and Vector2(P[k].x - p.x, P[k].z - p.z).length() < 4.4: k += 1
			var loc := t.global_transform.affine_inverse() * (P[k] as Vector3); t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.4, -1, 1); var v := t.speed(); t.throttle = clampf((s.speed - v) * 0.7 + 0.25, 0, 1) if v < s.speed else 0.0
			var f := -t.global_basis.z; f.y = 0; f = f.normalized(); var r := f.cross(Vector3.UP); var turn: float = (time / s.secs - 0.5) * 1.3; var off: Vector3 = (r * s.side * cos(turn) + f * (0.75 + sin(turn))) * (5.2 if s.low else 6.8) + Vector3.UP * (0.9 if s.low else 2.3)
			var want := p + off; want.y = maxf(want.y, main.world.height(want.x, want.z) + 0.7); eye = want if eye == Vector3.INF else eye.lerp(want, 0.06); cam.global_position = eye; cam.look_at(p + Vector3.UP * 0.25); main.world.tree_mat.set_shader_parameter("target", p + Vector3.UP * 0.9); main.sun.position = main.sun.position
			await get_tree().physics_frame; time += 1.0 / 120.0
		main.set_process(true)
	get_tree().quit()
## Drop into the middle of every tire pit, stop, and get out again, both ways, with trucks a player would bring: -- --side --only=pitout [--truck=xj]
func pitout() -> void:
	var S: SideTrails = main.side; var bad := []; var n := 0; var slowly := 0; var times := []
	for i in S.list.size():
		for p in S.list[i].get("pits", []):
			if p[0] != "tirepit": continue
			var k := int(p[1] / 2.0); var a := S.point(i, k - 1); var b := S.point(i, k + 1); var mid := (a + b) * 0.5; var way := (b - a) * Vector3(1, 0, 1); way = way.normalized()
			for dir in [1.0, -1.0]:
				use(bot.arg("truck") if bot.arg("truck") != "" else ["", "ridgeback", "ridgeback", "xj", "yj"][int(S.list[i].stars)], {} if bot.arg("stock") != "" else BUILT); main.obstacles.scatter_logs(5); var t: Truck = main.truck; idle(); t.mode = 2; t.locked = t.level("lockers") > 0; var f: Vector3 = way * dir
				t.place(Vector3(mid.x, main.world.height(mid.x, mid.z) + 1.9, mid.z), atan2(-f.x, -f.z)); await wait(240); var time := 0.0; var back := 0.0; var last := t.global_position; var still := 0.0; var push := 0.0; var out := false; var tries := 0
				while time < 90.0 and not out:
					var far := (t.global_position - mid).dot(f); var goal := mid + f * (far + 5.0) if absf(far) < float(p[2]) * 0.4 else S.point(i, k + int(roundf((far + 5.0) * dir / 2.0))); var loc := t.global_transform.affine_inverse() * goal; var dt := 1.0 / 120.0; time += dt
					if back > 0.0: back -= dt; t.throttle = 0.0; t.brake = 0.8; t.steer_in = sin(time * 3.0) * 0.6
					else:
						t.brake = 0.0; t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2 + (sin(time * 5.0) * 0.4 if still > 1.0 else 0.0), -1, 1); t.throttle = clampf((2.6 + push - t.speed()) * 0.7 + 0.35, 0.0, 1.0); still += dt
						if t.global_position.distance_to(last) > 1.2: last = t.global_position; still = 0.0
						if still > 3.5: back = 1.7; still = 0.0; push = minf(push + 0.8, 4.0); tries += 1; last = t.global_position
					out = far > float(p[2]) * 0.5 + (8.0 if dir > 0.0 else 5.5); await get_tree().physics_frame
				n += 1; slowly += int(time > 9.0); times.append(time); if not out: bad.append("%s %s" % [S.list[i].name, "forward" if dir > 0 else "back"])
				print("PIT %-18s %s  %s in %.0f s, %d tries, damage %.2f" % [S.list[i].name, "forward" if dir > 0 else "back   ", "out" if out else "STUCK", time, tries, t.damage])
	idle(); times.sort(); print("CHECK %s you can get out of every tire pit  %d of %d, middle %.0f s, %d took a fight %s" % ["ok  " if bad.is_empty() else "FAIL", n - bad.size(), n, times[times.size() / 2], slowly, bad])
