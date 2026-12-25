class_name WetTest
extends Node
## Checks for mud, water and rain. test_driver.gd starts these: -- --wet   and pictures: -- --wetpics=FOLDER
var main
var bot: TestDriver

func ok(nm: String, good: bool, note := "") -> void: print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func ticks(n: int) -> void:
	for k in n: await get_tree().physics_frame
func secs(s: float) -> void: await ticks(int(s * 120.0))
func idle() -> void: var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false; t.winching = false
func fit(up: Dictionary, id := "ridgeback") -> void: main.save.truck = id; main.save.up = {id: up}; main.truck.damage = 0.0; main.respawn_truck(true); idle(); main.world.mud.smooth_out()
func at(x: float, z: float, tx: float, tz: float) -> void:
	idle(); var yaw := atan2(x - tx, z - tz); main.truck.place(Vector3(x, main.world.height(x, z) + main.world.mud.thick(x, z) + 0.85, z), yaw, main.world.normal(x, z)); await secs(1.0)
func sink() -> float:
	var s := 0.0
	for w in main.truck.wheels: s = maxf(s, w.sink)
	return s
## Drive through a list of [x, z] at a steady speed. Returns {done, time, deepest, flooded, coughed, side, sink}.
func drive(path: Array, fast: float, limit := 40.0, hard := -1.0, stop := func() -> bool: return false) -> Dictionary:
	var t: Truck = main.truck; var i := 1; var r := {"done": false, "time": 0.0, "deepest": 0.0, "coughed": false, "flooded": false, "side": 0.0, "sink": 0.0, "slow": 99.0, "hint": false}
	while r.time < limit:
		await get_tree().physics_frame; r.time += 1.0 / 120.0; var p := t.global_position
		while i < path.size() and Vector2(path[i][0] - p.x, path[i][1] - p.z).length() < 4.0: i += 1
		if i >= path.size(): r.done = true; break
		var a := Vector2(path[i - 1][0], path[i - 1][1]); var b := Vector2(path[i][0], path[i][1]); var loc := t.global_transform.affine_inverse() * Vector3(b.x, p.y, b.y); t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1)
		var v := t.speed(); t.throttle = hard if hard >= 0.0 else clampf((fast - v) * 0.6 + 0.15, 0, 1); var deep := 0.0
		for w in t.wheels: deep = maxf(deep, w.water)
		r.deepest = maxf(r.deepest, deep); r.coughed = r.coughed or t.flood_time > 0.1 and not t.flooded; r.sink = maxf(r.sink, sink()); r.hint = r.hint or main.wet.stuck
		if deep > 0.2: r.side = maxf(r.side, absf((Vector2(p.x, p.z) - a).cross((b - a).normalized())))
		if r.time > 2.0: r.slow = minf(r.slow, v)
		if t.flooded: r.flooded = true; break
		if stop.call(): break
	idle(); return r
func trail(t: int, a: int, b: int) -> Array:
	var out := []
	for i in range(a, b, 2): var p: Vector3 = main.pt(t, i); out.append([p.x, p.z])
	return out
func ford(nm: String, l: String) -> Array:
	for f in main.world.data.fords:
		if f.name == nm:
			for q in f.lines:
				if q.name == l: return q.path
	return []
const SOUP := [[-318, 36.5], [-326, 40], [-334, 42], [-342, 42], [-350, 38], [-357, 32]]

func run() -> void:
	var only := bot.arg("wet")
	main.menu._go(); bot.active = true; main.save.money = 20000; main.settings.fuel = false; var t: Truck = main.truck; var mud: Mud = main.world.mud; var river: River = main.world.river
	if only == "bog":      # digging in, then rocking out, step by step
		fit({}); t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0
		var say_ := func(k) -> void: print("BOGT %s x %.1f v %.2f hung %.2f |" % [k, t.global_position.x, t.speed(), t.hung], t.wheels.map(func(q): return "sink %.2f thick %.2f mu %.2f spin %.0f load %d held %.1f" % [q.sink, q.thick, q.mu, q.spin, q.load, q.held]))
		for k in 10: await secs(1.0); say_.call(k)
		for u in range(-24, 60):
			var row := ""
			for q in range(-13, 14): var z: Vector3 = t.global_transform * Vector3(q * 0.12, 0, u * 0.12); row += "%4d" % roundi(mud.rut(z.x, z.z) * 100.0)
			print("MUDX %5.2f %s" % [u * 0.12, row])
		for k in 5:
			t.throttle = 0.0; t.brake = 0.35
			for q in 3:
				await secs(1.0); say_.call("back %d" % k); var line := ""
				for u in range(-6, 14): var z: Vector3 = t.global_transform * (t.wheels[2].hard + Vector3(0, 0, u * 0.12)); line += "%.2f/%.1f " % [mud.rut(z.x, z.z), mud.worked(z.x, z.z)]
				print("BOGT      from 0.7 m before to 1.5 m behind the rear wheel, mud %.2f gear %d gas rpm %.0f: " % [t.wheels[2].mud, t.gear, t.rpm], line)
			t.brake = 0.0; t.throttle = 0.35; await secs(1.2); say_.call("forth %d" % k)
		get_tree().quit(); return
	if only == "slot":
		fit({}); await lane(0.3)
		for q in [[0.0, false, "fresh"], [0.0, false, "same again"], [0.9, false, "spinning"], [0.0, true, "a friend as we see them, on fresh mud"]]:
			if q[2] != "same again": mud.smooth_out()
			var u := Time.get_ticks_usec()
			for k in 200: mud.slot(LANE[0] - 18.0 + k * 0.18, LANE[1], 0.18, 0.16, 0.0, q[0], q[1])
			print("COST slot %s: %.0f us" % [q[2], (Time.get_ticks_usec() - u) / 200.0])
		get_tree().quit(); return
	if only == "six": await six(); get_tree().quit(); return
	if only == "probe":
		var own: Dictionary = Truck.TRUCKS.ridgeback
		own.tire_width = 0.44; fit({}); await lane(0.3); t = main.truck; t.mode = 1; t.place(Vector3(LANE[0] - 18.0, main.world.height(LANE[0], LANE[1]) + 1.05, LANE[1]), -PI / 2.0); await secs(2.0)
		for k in 720:
			t.throttle = clampf((3.0 - t.speed()) * 0.6 + 0.15, 0.0, 1.0); await get_tree().physics_frame
			if k % 20 == 0 and k > 360: print("MUDX x %.2f z %.2f v %.2f" % [t.global_position.x, t.global_position.z, t.speed()], [t.wheels[0], t.wheels[2]].map(func(z): return "sink %.3f slip %.2f churn %.2f rut %.2f load %d w %d work %.2f th %.2f" % [z.sink, z.slip, z.churn, mud.rut(z.hit.x, z.hit.z), z.load, z.weight, mud.worked(z.hit.x, z.hit.z), z.thick]))
		own.erase("tire_width"); fit({}); await lane(0.45); t = main.truck; t.mode = 1; t.place(Vector3(LANE[0], main.world.height(LANE[0], LANE[1]) + 1.05, LANE[1]), -PI / 2.0); await secs(1.5)
		for k in 480:
			t.throttle = clampf((0.7 - absf(t.wheels[2].spin) * t.radius) * 0.6, 0.0, 0.4); await get_tree().physics_frame; t.linear_velocity.x *= 0.96
			if k % 60 == 0: print("MUDX ", t.wheels.map(func(z): return "sink %.3f slip %.2f spin %.1f churn %.2f rut %.2f load %d" % [z.sink, z.slip, z.spin * t.radius, z.churn, mud.rut(z.hit.x, z.hit.z), z.load]))
		get_tree().quit(); return
	if only == "table": await moving(); get_tree().quit(); return
	if only != "mud": await ruts()
	if only == "ruts": get_tree().quit(); return
	# ---------- mud
	fit({}); t.mode = 1; var road := trail(2, 58, 82); await at(road[0][0], road[0][1], road[1][0], road[1][1]); var r := await drive(road, 5.0, 45.0)
	ok("stock truck crosses medium mud with steady gas", r.done and not r.hint, "%.1f s, sank %.2f m, slowest %.1f m/s" % [r.time, r.sink, r.slow]); var here := t.global_position
	var mid: Vector3 = main.pt(2, 64); var deep := 0.0
	for k in 41: var q: Vector3 = mid + (main.pt(2, 65) - mid).cross(Vector3.UP).normalized() * (k - 20) * 0.1; deep = maxf(deep, mud.rut(q.x, q.z))
	ok("it leaves ruts", deep > 0.05, "%.2f m deep" % deep)
	fit({}); t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0; await secs(8.0); var stood := t.global_position; var hint: bool = main.wet.stuck; await secs(3.0); hint = hint or main.wet.stuck; var moved := t.global_position.distance_to(stood)
	print("BOG at ", t.global_position, " mud ", t.wheels.map(func(w): return [snappedf(w.mud, 0.01), snappedf(w.sink, 0.01), snappedf(w.spin, 0.1), w.kind]), " gear ", t.gear, " v ", t.speed(), " rpm ", t.rpm, " dead ", t.damage)
	# it creeps, then slips ahead now and then, in 0.34 just the same: about 10 m in 30 s of full gas
	ok("full wheelspin digs into the deep bog", moved < 2.5 and sink() > 0.3, "sank %.2f of %.2f m, moved %.2f m" % [sink(), t.wheels[0].mud, moved]); ok("a clear hint comes up", hint)
	idle(); var down := t.global_position; await secs(0.6); var tries := 0
	for k in 6:      # rock it: back up gently, then forward, then back, like the hint says
		tries += 1; t.throttle = 0.0; t.brake = 0.35; await secs(3.5); if t.global_position.distance_to(down) > 7.0: break
		t.brake = 0.0; t.throttle = 0.35; await secs(1.2)
	ok("easing off and backing up gets it out", t.global_position.distance_to(down) > 5.0, "%.1f m after %d tries" % [t.global_position.distance_to(down), tries]); idle()
	var each := []; var all_out := true      # and every other truck, straight from the shop, dug in with full gas for 5 seconds
	for id in Truck.TRUCKS:
		if id == "ridgeback": continue
		fit({}, id); t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0; await secs(5.0); idle(); var hole := t.global_position; var dug_in := sink(); var n := 0
		for k in 10:
			n += 1; t.throttle = 0.0; t.brake = 0.4; await secs(3.5); if t.global_position.distance_to(hole) > 5.0: break
			t.brake = 0.0; t.throttle = 0.35; await secs(1.2)
		idle(); all_out = all_out and t.global_position.distance_to(hole) > 5.0; each.append("%s: %.2f deep, %.1f m after %d" % [id, dug_in, t.global_position.distance_to(hole), n])
	ok("every stock truck can rock itself out", all_out, str(each))
	var far := []
	for q in [["2H stock", {}, 0], ["4H stock", {}, 1], ["4L stock", {}, 2], ["4L with level 3 tires", {"tires": 3}, 2]]:
		fit(q[1]); t.mode = q[2]; await at(-323, 39, -334, 42); var s0 := t.global_position; r = await drive(SOUP, 3.0, 22.0); far.append(t.global_position.distance_to(s0) + (40.0 - r.time if r.done else 0.0)); print("   %s: %.1f m in %.0f s, sank %.2f%s" % [q[0], t.global_position.distance_to(s0), r.time, r.sink, ", through" if r.done else ""])
	ok("low range and mud tires beat stock two wheel drive", far[3] > far[0] + 4.0 and far[3] >= far[1], str(far.map(func(x): return snappedf(x, 0.1))))
	fit({"winch": 1}); t.mode = 1; await at(-334, 42, -342, 42); t.throttle = 1.0; await secs(6.0); idle(); var got := t.winch_attach()
	if got: var l0 := t.global_position.distance_to(t.winch_point); t.winching = true; await secs(9.0); ok("the winch pulls it out", l0 - t.global_position.distance_to(t.winch_point) > 5.0, "%.1f m closer" % (l0 - t.global_position.distance_to(t.winch_point)))
	else: ok("the winch finds something in the bog", false)
	idle(); t.winch_on = false
	fit({}); mud.press(self, Vector3(-334, 0, 42), main.world.height(-334, 42) + 0.1); var c0 := mud.rut(-334, 42); await secs(20.0); ok("ruts stay, the walls only slump a little", mud.rut(-334, 42) > c0 * 0.75 and c0 > 0.2, "%.2f, later %.2f m" % [c0, mud.rut(-334, 42)]); var keep: float = mud.rules.rut_minutes; mud.rules.rut_minutes = 1.0; await secs(95.0); ok("and flow shut in the end", mud.rut(-334, 42) < 0.02, "%.2f m" % mud.rut(-334, 42)); mud.rules.rut_minutes = keep
	if only == "mud": get_tree().quit(); return
	# ---------- water
	var jump := 0.0; var over := 0; var odd := []
	for k in river.pts.size() - 1:
		for s in 4:
			var a := river.pts[k].lerp(river.pts[k + 1], s / 4.0); var b := river.pts[k].lerp(river.pts[k + 1], (s + 1) / 4.0); jump = maxf(jump, absf(river.level_at(a) - river.level_at(b)) - absf(a.y - b.y))
			var d := river.depth_at(Vector3(a.x, main.world.height(a.x, a.z), a.z)); if d < 0.1 or d > 2.6: over += 1; odd.append([k, snappedf(d, 0.01)])
	ok("the creek is smooth, with water in its bed all the way", jump < 0.02 and over < 6, "worst step %.3f m, %d odd spots of %d" % [jump, over, (river.pts.size() - 1) * 4] + (str(odd) if over > 5 else ""))
	for f in ["Muddy Creek Ford", "Lakeshore Ford", "Miller's Crossing", "The Flats"]:
		for back in [false, true]:
			var p: Array = ford(f, "shallow").duplicate()
			if back: p.reverse()
			fit({}); t.mode = 1; await at(p[0][0], p[0][1], p[1][0], p[1][1]); r = await drive(p, 4.0); ok("%s, shallow line%s, stock" % [f, " back" if back else ""], r.done and not r.coughed, "%.1f s, %.2f m deep, pushed %.1f m aside" % [r.time, r.deepest, r.side])
	for f in ["Muddy Creek Ford", "Lakeshore Ford", "Miller's Crossing"]:
		var p := ford(f, "deep")
		fit({}); t.mode = 1; await at(p[0][0], p[0][1], p[1][0], p[1][1]); r = await drive(p, 2.5); ok("%s, deep line drowns a stock truck, after a warning" % f, r.flooded and r.coughed, "%.2f m deep, damage %.2f" % [r.deepest, t.damage])
		fit({"snorkel": 1, "tires": 1}); t.mode = 1; await at(p[0][0], p[0][1], p[1][0], p[1][1]); r = await drive(p, 4.0); ok("%s, deep line with a snorkel" % f, r.done and not r.flooded, "%.1f s, %.2f m deep, slowest %.1f" % [r.time, r.deepest, r.slow])
	# the current: parked in neutral in the deep part and in the shallow part
	for q in [["shallow", 0.0, 0.4], ["deep", 0.3, 9.0]]:
		fit({"snorkel": 1}); var l := ford("Lakeshore Ford", q[0]); var best := 0; var dmax := 0.0
		for k in l.size(): var d := river.depth_at(Vector3(l[k][0], main.world.height(l[k][0], l[k][1]), l[k][1])); if d > dmax: dmax = d; best = k
		await at(l[best][0], l[best][1], l[best + 1][0], l[best + 1][1]); var s0 := t.global_position; await secs(6.0); var m := Vector2(t.global_position.x - s0.x, t.global_position.z - s0.z).length(); ok("current at the %s line" % q[0], m >= q[1] and m <= q[2], "moved a parked truck %.2f m in 6 s in %.2f m of water" % [m, dmax])
	# swept away: engine off, dropped in the middle of the creek in many places. It must never be lost for good
	var lost := 0; var where := []
	for k in range(4, river.pts.size() - 2, 9):
		fit({"snorkel": 1}); var c := river.pts[k]; var n := river.pts[k + 1]; await at(c.x, c.z, n.x, n.z); t.mode = 2; await secs(3.0); t.throttle = 0.6; await secs(5.0); idle(); main.recover(); t.handbrake = true; await secs(3.5)
		if t.global_basis.y.y < 0.6 or river.depth_at(t.global_position - Vector3.UP * 0.5) > 0.6 or t.linear_velocity.length() > 1.0: lost += 1; where.append([k, t.global_position, t.global_basis.y.y, t.linear_velocity.length()])
	ok("no truck is ever lost in the creek", lost == 0, "%d bad %s" % [lost, where])
	# let the current have a truck in every deep pool, then drive out from wherever it ends up
	for f in ["Muddy Creek Ford", "Lakeshore Ford", "Miller's Crossing"]:
		fit({"snorkel": 1, "tires": 1}); var l := ford(f, "deep"); var best := 0; var dmax := 0.0
		for k in l.size(): var d := river.depth_at(Vector3(l[k][0], main.world.height(l[k][0], l[k][1]), l[k][1])); if d > dmax: dmax = d; best = k
		await at(l[best][0], l[best][1], l[best + 1][0], l[best + 1][1]); var s0 := t.global_position; t.mode = 0; t.throttle = 0.001; await secs(12.0); var drift := t.global_position.distance_to(s0); t.mode = 2; var out := false
		for way in [[l[-1], 0.0], [l[0], 3.0], [l[-1], 0.0]]:      # as a person would: try one bank, back off, try the other
			if way[1] > 0.0: t.throttle = 0.0; t.brake = 0.5; await secs(way[1]); idle()
			r = await drive([[t.global_position.x, t.global_position.z], way[0]], 3.0, 18.0); out = r.done
			if out: break
		if not out and t.flooded: idle(); main.recover(); t.handbrake = true; await secs(3.5); out = t.global_basis.y.y > 0.8 and river.depth_at(t.global_position - Vector3.UP * 0.5) < 0.5      # it went under: then the tow has to work
		ok("%s, swept away: driven out, or towed out" % f, out, "out %s, flooded %s, rolled %.2f, to %s, drifted %.1f m, now at %s, up %.2f, %s" % [out, t.flooded, t.global_basis.y.y, str(l[-1]), drift, t.global_position.snapped(Vector3.ONE * 0.1), t.global_basis.y.y, t.wheels.map(func(w): return "%s %.1f" % [w.kind, w.slip])])
	# the trailer behind us, through the first ford
	fit({}); main.net.haul.buy(); var lp := ford("Lakeshore Ford", "shallow"); await at(lp[0][0], lp[0][1], lp[1][0], lp[1][1]); main.net.haul.mine.follow(t); t.mode = 1; await secs(1.0); r = await drive(lp, 4.0, 60.0); ok("tows the trailer through a ford", r.done and main.net.haul.mine.tow == t, "%.1f s, slowest %.1f" % [r.time, r.slow]); main.net.haul.mine.free(); main.net.haul.mine = null
	# a friend's truck leaves ruts here too, with nothing sent for it
	fit({}); await at(road[5][0], road[5][1], road[6][0], road[6][1]); var g := Truck.new(); g.freeze = true; main.net.add_child(g); g.setup(main, "xj", {}, Color.RED, 0.0); g.collision_layer = 0; g.collision_mask = 0; main.net.ghosts[99] = g; var gp := Vector3.ZERO
	for k in 60: gp = Vector3(road[7][0], 0, road[7][1]).lerp(Vector3(road[8][0], 0, road[8][1]), k / 60.0); gp.y = main.world.height(gp.x, gp.z) + mud.thick(gp.x, gp.z) - 0.12 + g.radius + g.wheels[0].length - g.wheels[0].hard.y; g.global_position = gp; await get_tree().physics_frame
	var wp: Vector3 = g.global_transform * g.wheels[3].hard; ok("friends' trucks leave ruts", mud.rut(wp.x, wp.z) > 0.08, "%.2f m" % mud.rut(wp.x, wp.z)); main.net.ghosts.erase(99); g.free()
	river.raise(0.4, true); fit({"lift": 1}); var hp := ford("Muddy Creek Ford", "shallow"); t.mode = 1; await at(hp[0][0], hp[0][1], hp[1][0], hp[1][1]); r = await drive(hp, 4.0); ok("high water: shallow line still works", r.done and not r.flooded, "%.2f m deep" % r.deepest); river.raise(0.0, true)
	main.world.weather.rain(1.0, true); fit({}); t.mode = 1; await at(road[0][0], road[0][1], road[1][0], road[1][1]); r = await drive(road, 5.0, 45.0); ok("rain: main mud still passable", r.done, "%.1f s, sank %.2f m" % [r.time, r.sink]); main.world.weather.rain(0.0, true)
	# ---------- what it costs
	fit({}); await at(road[4][0], road[4][1], road[5][0], road[5][1]); t.throttle = 0.6; await secs(0.5); var w: Truck.Wheel = t.wheels[0]; var spots := PackedVector3Array(); var u0 := Time.get_ticks_usec()
	for k in 1000: mud.under(t, w, w.length, 0.0); mud.grip(t, w, 0.0)
	var u1 := Time.get_ticks_usec()
	for x in t.wheels: spots.append(x.hard)
	for k in 1000: river.push(t, spots)
	var u2 := Time.get_ticks_usec()
	for k in 200: main.wet._physics_process(0.0)
	var u3 := Time.get_ticks_usec()
	for k in 200: main.wet._process(0.0)
	var u4 := Time.get_ticks_usec()
	for k in 200: mud._process(0.0)
	var u5 := Time.get_ticks_usec()
	for k in 500: mud.slot(-334, 42 + k * 0.002, 0.3, 0.15, 0.0)
	var u6 := Time.get_ticks_usec()
	print("COST on this PC: mud %.0f us a truck a tick, water %.0f, ruts check %.0f a tick, looks %.0f a frame, rut keeping %.0f a frame, one rut stamp %.0f" % [(u1 - u0) / 250.0, (u2 - u1) / 1000.0, (u3 - u2) / 200.0, (u4 - u3) / 200.0, (u5 - u4) / 200.0, (u6 - u5) / 500.0])
	await six()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()

## A test lane: a strip of even mud on flat ground, as deep as we like. The map editor's brush does the same.
const LANE := [30.0, -56.0]
func lane(deep: float) -> void:
	var m: Mud = main.world.mud; var L: MapLayer = main.packs; m.smooth_out()
	if not L.awake: L.wake(); L.set_bare([[LANE[0], LANE[1], 40.0]])
	var c := L.top(LANE[0], LANE[1]); var r := Rect2i(int((0.0 + World.HALF) / 2.0), int((-66.0 + World.HALF) / 2.0), 31, 11)
	for q in r.size.x * r.size.y:
		var x := r.position.x + q % r.size.x; var z := r.position.y + q / r.size.x; var i: int = z * World.N + x; var own: float = L.h0[i] + L.b0[i * m.step + 1] / 255.0 * m.full; L.dq[i] = roundi((c - own) * 100.0); L.dm[i] = roundi(deep / m.full * 255.0) - L.b0[i * m.step + 1] if x > r.position.x + 1 and x < r.end.x - 2 else 0
	L.touch(r); L.reshape(r); L.wet_ground(r); L.finish(); await ticks(3)
## Put a truck on the lane and look at what it does. go: metres a second it wants, or -1 for full gas.
func run_lane(id: String, up: Dictionary, mode: int, deep: float, go: float, time := 8.0, kg := 0.0) -> Dictionary:
	fit(up, id); await lane(deep); var t: Truck = main.truck; t.mode = mode; t.locked = t.level("lockers") > 0
	if kg > 0.0: t.carry(kg, Vector3(0, 0.6, 0.8))
	var x0: float = LANE[0] - 18.0; t.place(Vector3(x0, main.world.height(x0, LANE[1]) + deep + 0.75, LANE[1]), -PI / 2.0); await secs(2.0); var r := {"stood": sink(), "far": 0.0, "time": 0.0, "sink": 0.0, "hung": 0.0, "clog": 0.0, "top": 0.0}; var s0 := t.global_position
	while r.time < time and r.far < 34.0:
		t.throttle = 1.0 if go < 0.0 else clampf((go - t.speed()) * 0.6 + 0.15, 0.0, 1.0); t.steer_in = clampf((t.global_position.z - LANE[1]) * 0.3 + (atan2(-t.global_basis.z.z, -t.global_basis.z.x)) * 1.5, -1, 1); await get_tree().physics_frame
		r.time += 1.0 / 120.0; r.far = t.global_position.x - s0.x; r.sink = maxf(r.sink, sink()); r.hung = maxf(r.hung, t.hung); r.top = maxf(r.top, t.speed())
		for w in t.wheels: r.clog = maxf(r.clog, w.clog)
	r.end = sink(); r.v = t.speed(); idle(); return r
## Mud below and above the flat, in litres.
func litres() -> Vector2:
	var m: Mud = main.world.mud; var low := 0; var high := 0
	for b in m._used.values():
		for z in range(Mud.EDGE, Mud.W - Mud.EDGE):
			for x in range(Mud.EDGE, Mud.W - Mud.EDGE):
				var v: int = b.ruts[(z * Mud.W + x) * 4] - 128
				if v < 0: low -= v
				else: high += v
	return Vector2(low, high) * Mud.UNIT * Mud.RES * Mud.RES * 1000.0
## The deepest cell across the lane at x, and the highest bank there.
func across(x: float) -> Vector2:
	var m: Mud = main.world.mud; var r := Vector2.ZERO
	for k in range(-40, 41): var v := m.rut(x, LANE[1] + k * 0.1); r = Vector2(maxf(r.x, v), maxf(r.y, -v))
	return r
## The usual depth of the rut along the part that was driven.
func along(a := -10.0, b := 6.0) -> Vector2:
	var s := Vector2.ZERO; var n := 0
	for k in range(int(a), int(b)): s += across(LANE[0] + k); n += 1
	return s / n
## What the new mud has to do, measured on the lane.
func ruts() -> void:
	var t: Truck; var m: Mud = main.world.mud; var r := {}; var s := Vector2.ZERO
	# weight and tires
	await run_lane("ridgeback", {}, 1, 0.3, 3.0, 9.0); var light := along(); await run_lane("ridgeback", {}, 1, 0.3, 3.0, 9.0, 1400.0); var heavy := along()
	ok("a heavy load makes deeper ruts", heavy.x > light.x + 0.02, "empty %.3f m, with 1400 kg %.3f m" % [light.x, heavy.x])
	var own: Dictionary = Truck.TRUCKS.ridgeback; var wides := []
	for w in [0.2, 0.32, 0.44]: own.tire_width = w; await run_lane("ridgeback", {}, 1, 0.3, 3.0, 9.0); wides.append(along().x)
	own.erase("tire_width"); ok("narrow tires sink more than wide ones", wides[0] > wides[1] + 0.015 and wides[1] > wides[2] + 0.01, "20, 32 and 44 cm wide: %.3f, %.3f, %.3f m" % wides)
	# the mud goes somewhere
	await run_lane("ridgeback", {}, 1, 0.3, 3.0, 9.0); var l := litres(); s = along(); ok("what the wheels push out lies beside the rut", l.y > l.x * 0.5 and l.y < l.x * 0.85 and s.y > 0.03, "%.0f litres out, %.0f litres in banks (%.0f%%, the rest is pressed into the ground), banks %.3f m high" % [l.x, l.y, l.y / l.x * 100.0, s.y])
	var before := s.x; await secs(60.0); ok("a minute later the ruts are still there", along().x > before * 0.8, "%.3f, then %.3f m" % [before, along().x])
	# passes: clay packs, bog gets looser
	for q in [[0.2, "clay"], [0.42, "bog"]]:
		var deep := []; var work := 0.0; fit({"tires": 2}); await lane(q[0]); t = main.truck; t.mode = 2
		for k in 6:
			var x0: float = LANE[0] - 18.0; t.place(Vector3(x0, main.world.height(x0, LANE[1]) + q[0] + 0.75, LANE[1]), -PI / 2.0); var time := 0.0
			while time < 14.0 and t.global_position.x < LANE[0] + 14.0: t.throttle = clampf((3.5 - t.speed()) * 0.6 + 0.15, 0.0, 1.0); t.steer_in = clampf((t.global_position.z - LANE[1]) * 0.3 + atan2(-t.global_basis.z.z, -t.global_basis.z.x) * 1.5, -1, 1); await get_tree().physics_frame; time += 1.0 / 120.0
			idle(); deep.append(snappedf(along().x, 0.001))
		work = m.worked(LANE[0], LANE[1] + t.spec.track * 0.5); var first: float = deep[0]; var second: float = deep[2] - deep[0]; var last: float = deep[5] - deep[2]
		ok(("%s: the first pass does most, then it is packed" if q[1] == "clay" else "%s: every pass digs a bit deeper, less each time") % q[1], first > 0.07 and deep[5] >= first - 0.012 and second < first * (0.3 if q[1] == "clay" else 0.6) and last <= second + 0.01, "%s m" % str(deep)); ok("%s: passes %s it" % [q[1], "pack" if q[1] == "clay" else "loosen"], work < -0.2 if q[1] == "clay" else work > 0.1, "%.2f" % work)
	# the right foot: spinning on the spot, and the same time with a gentle foot
	var dug := []
	for gas in [0.0, 1.0]:
		fit({}); await lane(0.3); t = main.truck; t.mode = 1; t.place(Vector3(LANE[0], main.world.height(LANE[0], LANE[1]) + 0.85, LANE[1]), -PI / 2.0); await secs(1.0); m.smooth_out()
		for w in t.wheels: w.sink = 0.15
		await secs(6.0); var s0 := sink(); var x0 := t.global_position.x; var time := 0.0
		while time < 4.0: t.throttle = 1.0 if gas > 0.5 else clampf((0.7 - absf(t.wheels[2].spin) * t.radius) * 0.6, 0.0, 0.4); await get_tree().physics_frame; time += 1.0 / 120.0; t.linear_velocity.x = 0.0      # something holds it
		print("   stood %.3f, after %.3f, moved %.2f m, spin %.1f" % [s0, sink(), t.global_position.x - x0, t.wheels[2].spin * t.radius]); dug.append([sink() - s0, t.global_position.x - x0]); idle()
	ok("spinning on the spot digs a hole, a gentle foot does not", dug[1][0] > dug[0][0] + 0.04 and dug[0][0] < 0.015, "gentle %.3f m deeper, full gas %.3f m" % [dug[0][0], dug[1][0]])
	var pile := across(LANE[0] - 2.2); print("   thrown behind the rear wheels: %.3f m high" % pile.y)
	# the tread
	r = await run_lane("ridgeback", {}, 2, 0.2, 1.5, 9.0); t = main.truck; var full_ := 0.0; for w in t.wheels: full_ += w.clog * 0.25
	t.throttle = 1.0; await secs(2.6); var clean_ := 0.0; for w in t.wheels: clean_ += w.clog * 0.25
	idle(); ok("the tread fills up at a crawl and wheel speed throws it clean", full_ > 0.6 and clean_ < full_ - 0.25, "%.2f, then %.2f" % [full_, clean_])
	# a rut leads the truck: let go of the wheel beside the rut's middle, on flat mud and in a rut
	var off := []
	for deep in [false, true]:
		fit({}); await lane(0.4); t = main.truck; t.mode = 2
		if deep:
			for x in range(-150, 200): for q in [-1.0, 1.0]: m.slot(LANE[0] + x * 0.12, LANE[1] + q * t.spec.track * 0.5, 0.3, 0.17, 0.0)
		t.place(Vector3(LANE[0] - 14.0, main.world.height(LANE[0], LANE[1]) + 0.95, LANE[1]), -PI / 2.0); await secs(1.0); var time := 0.0
		while time < 6.0: t.throttle = clampf((3.0 - t.speed()) * 0.6 + 0.15, 0.0, 1.0); t.steer_in = 0.18; await get_tree().physics_frame; time += 1.0 / 120.0
		off.append(absf(t.global_position.z - LANE[1])); idle()
	ok("deep ruts hold the truck against the steering wheel", off[1] < off[0] * 0.6, "%.2f m to the side on flat mud, %.2f m in the ruts" % off)
	# hanging on the axles
	r = await run_lane("ridgeback", {}, 1, 0.6, -1.0, 6.0); ok("in a deep hole the axles carry some of the weight", r.hung > 0.05 and r.hung < 0.36, "up to %.0f%%" % (r.hung * 100.0))
	# water seeps in
	var wet_ := []
	for q in [0.2, 0.5]:
		await lane(q); m.slot(LANE[0], LANE[1], q * 0.8, 0.16, 0.0); await secs(25.0); var b: Mud.Block = m.blocks[Vector2i(floori((LANE[0] + World.HALF) / 16.0), floori((LANE[1] + World.HALF) / 16.0))]; var top := 0
		for i in range(3, b.ruts.size(), 4): top = maxi(top, b.ruts[i])
		wet_.append(top * Mud.UNIT)
	ok("water stands in a bog rut and not in a clay rut", wet_[0] < 0.02 and wet_[1] > 0.08, "%.2f and %.2f m" % [wet_[0], wet_[1]])
	# over the network
	var l0 := [[-333.98, 41.27, 0.31, 0.16, 1.2, 0.0], [812.5, -640.2, 0.55, 0.13, 5.9, 0.8], [30.0, -56.0, 0.2, 0.16, 3.0, -1.0]]; var l1 := MudNet.unpack(MudNet.pack(l0)); var bad := 0.0
	for i in 3: for q in 4: bad = maxf(bad, absf(l0[i][q] - l1[i][q]))
	ok("a slot survives the trip in 7 bytes", bad < 0.04 and MudNet.pack(l0).size() == 21 and l1[2][5] == -1.0 and absf(l1[1][5] - 0.8) < 0.05, "off by %.3f m at most" % bad)
	await run_lane("ridgeback", {}, 1, 0.3, 3.0, 9.0); var most := 0
	for b in m._used.values(): most = maxi(most, MudNet.flat(b.ruts).compress(FileAccess.COMPRESSION_ZSTD).size())
	ok("a square full of ruts packs small", most < 4000, "%d bytes" % most)
	print("PACKED %d squares of mud on the map" % m.blocks.size())
func moving() -> void:
	for d in [0.08, 0.2, 0.35, 0.5, 0.62]:
		for q in [["K10 4H", "ridgeback", {}, 1], ["K10 4L", "ridgeback", {}, 2], ["K10 2H", "ridgeback", {}, 0], ["K10 tires3 4L", "ridgeback", {"tires": 3}, 2], ["YJ 4L", "yj", {}, 2], ["Mule 4L", "oldmule", {}, 2]]:
			var line := ""
			for go in [1.5, 4.0, -1.0]:
				var r := await run_lane(q[1], q[2], q[3], d, go); line += "| go %.1f: %.0f m in %.0f s, stood %.2f sank %.2f hung %.2f clog %.1f end v %.1f " % [go, r.far, r.time, r.stood, r.sink, r.hung, r.clog, r.v]
			print("MUDX %.2f %-14s %s" % [d, q[0], line])

## What six trucks churning in mud cost: ours and five friends', whose slots come over the network at the usual pace. In milliseconds, on this PC.
func six() -> void:
	fit({}); await at(-323, 39, -334, 42); var m: Mud = main.world.mud; var t: Truck = main.truck; var made := []; var r := MudNet.new(); r.main = main; r.net = main.net
	for k in 5:
		var g := Truck.new(); g.freeze = true; main.net.add_child(g); g.setup(main, ["xj", "yj", "oldmule", "ridgeback", "homesteader"][k], {}, Color.RED, 0.0); g.collision_layer = 0; g.collision_mask = 0; main.net.ghosts[90 + k] = g; made.append(g)
	var step := 0.0; var frame := 0.0; var worst := 0.0; var n := 0; var cells := 0; t.throttle = 0.7; m.share = true; main.net.process_mode = Node.PROCESS_MODE_DISABLED; main.net.on = true; main.wet.set_physics_process(false); m.set_process(false); main.wet.set_process(false)
	for k in 600:
		var u := Time.get_ticks_usec()
		for w in t.wheels: m.under(t, w, w.length, 0.0); m.grip(t, w, 0.0)
		m.belly(t, 0.0); main.wet._physics_process(1.0 / 120.0)
		for i in 5:      # each of them drives a circle at 4 m/s
			var g: Truck = made[i]; var a := k / 120.0 * 4.0 / 6.0 + i; var p := Vector3(-336.0 + cos(a) * (4.0 + i), 0, 41.0 + sin(a) * 3.0); p.y = main.world.height(p.x, p.z) + m.thick(p.x, p.z) - 0.2 + g.radius + g.wheels[0].length - g.wheels[0].hard.y; g.global_position = p; g.rotation.y = -a
			if k % 5 == i: for w in g.wheels: var z: Vector3 = g.global_transform * w.hard; m.slot(z.x, z.z, 0.3, 0.16, a)
		var d := (Time.get_ticks_usec() - u) / 1000.0; step += d; worst = maxf(worst, d); n += 1
		if k % 2 == 0: u = Time.get_ticks_usec(); m._process(1.0 / 60.0); main.wet._process(1.0 / 60.0); frame += (Time.get_ticks_usec() - u) / 1000.0
		await get_tree().physics_frame
	main.net.on = false; main.net.process_mode = Node.PROCESS_MODE_ALWAYS; m.share = false; main.wet.set_physics_process(true); m.set_process(true); main.wet.set_process(true)
	for k in 5: main.net.ghosts.erase(90 + k); made[k].free()
	idle(); r.free(); print("COST with six trucks in mud: %.2f ms a physics step (worst %.1f), %.2f ms a frame for ruts and looks" % [step / n, worst, frame / (n / 2)])
## Two players and the same ruts: -- --mud2=host --port=7841   and   -- --mud2=127.0.0.1:7841 --port=7841
## Heights in a band across a stretch of trail, every 20 cm.
func band(road: Array) -> PackedFloat32Array:
	var l := PackedFloat32Array(); var m: Mud = main.world.mud
	for i in range(1, road.size() - 1):
		var a := Vector2(road[i][0], road[i][1]); var d := (Vector2(road[i + 1][0], road[i + 1][1]) - a).normalized()
		for k in range(-14, 15): var p := a + Vector2(-d.y, d.x) * k * 0.2; l.append(m.rut(p.x, p.y))
	return l
## How alike two bands are: [usual depth in the ruts there, usual difference in those cells, shares of ruts missing here].
static func alike(mine: PackedFloat32Array, theirs: PackedFloat32Array) -> Array:
	var deep := 0.0; var off := 0.0; var gone := 0; var n := 0
	for i in mini(mine.size(), theirs.size()):
		if theirs[i] < 0.05: continue
		n += 1; deep += theirs[i]; off += absf(mine[i] - theirs[i]); gone += int(mine[i] < theirs[i] * 0.5)
	return [deep / maxi(n, 1), off / maxi(n, 1), gone / float(maxi(n, 1)), n]
func duo() -> void:
	var host: bool = bot.arg("mud2") == "host"; var net: Net = main.net; main.settings.name = "Sam" if host else "Ben"; main.jobs.quiet = true; main.jobs.wipe(); var tell := func(nm: String, good: bool, note := "") -> void: ok(("Host: " if host else "Ben: ") + nm, good, note)
	var pause := func(s: float) -> void: await get_tree().create_timer(s).timeout
	var meet := func(n: int) -> bool: net._test_step.rpc(n); return await bot.until(func(): return net.test_step >= n, 90.0)
	var near_ := trail(2, 58, 82); var far_ := trail(2, 183, 211); bot.active = true; main.settings.fuel = false; var t: Truck
	if host: main.menu._go(); bot.active = true; fit({}); t = main.truck; t.mode = 1; await at(near_[0][0], near_[0][1], near_[1][0], near_[1][1]); await drive(near_, 5.0, 45.0); main.menu.show_together(); await pause.call(0.3); main.menu._host(); print("Sam: READY")
	else:
		main.menu.show_together()
		for k in 60:      # Sam drives his ruts first, and hosts after that
			await pause.call(2.0); net.join(bot.arg("mud2")); if await bot.until(func(): return net.on or net.joining <= 0.0, 20.0) and net.on: break
	tell.call("connects", await bot.until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 300.0)); bot.active = true
	if not net.on: get_tree().quit(); return
	t = main.truck; await meet.call(1)
	if host:      # the ruts from before Ben came
		await bot.until(func(): return not net.ruts.busy() and net.ruts.sent > 0, 60.0); await pause.call(1.5); net._test_list.rpc(band(near_)); tell.call("packs the old ruts small", net.ruts.sent < 90000 and net.ruts.biggest <= 900, "%d bytes, biggest piece %d" % [net.ruts.sent, net.ruts.biggest])
	else:
		await bot.until(func(): return net.has_meta("list"), 90.0); var q := alike(band(near_), net.get_meta("list", PackedFloat32Array())); net.remove_meta("list"); tell.call("a late friend finds the ruts from before", q[3] > 20 and q[1] < 0.025 and q[2] < 0.05, "%.2f m deep there, %.3f m off, %.0f%% missing, %d spots" % [q[0], q[1], q[2] * 100.0, q[3]])
	await meet.call(2); net.ruts.sent = 0; net.ruts.biggest = 0
	if not host:      # Ben drives far away, where Sam does not even see his truck
		fit({}); t = main.truck; t.mode = 1; await at(far_[0][0], far_[0][1], far_[1][0], far_[1][1]); var t0 := Time.get_ticks_msec(); await drive(far_, 5.0, 60.0); t.throttle = 1.0; await secs(3.0); idle(); var took := (Time.get_ticks_msec() - t0) / 1000.0; await pause.call(1.0); net._test_list.rpc(band(far_)); tell.call("sends little while driving in mud", net.ruts.sent / took < 2500.0 and net.ruts.biggest <= 900, "%.0f bytes a second, biggest message %d" % [net.ruts.sent / took, net.ruts.biggest])
	else:
		await bot.until(func(): return net.has_meta("list"), 120.0); await pause.call(1.0); var q := alike(band(far_), net.get_meta("list", PackedFloat32Array())); net.remove_meta("list"); tell.call("a friend's ruts from far away are the same here", q[3] > 10 and q[1] < 0.02 and q[2] < 0.05, "%.2f m deep there, %.3f m off, %.0f%% missing, %d spots, truck %.0f m away" % [q[0], q[1], q[2] * 100.0, q[3], net.ghosts.values()[0].global_position.distance_to(t.global_position)])
	await meet.call(3)
	if host: fit({}); t = main.truck; t.mode = 1; await at(near_[0][0], near_[0][1], near_[1][0], near_[1][1]); await meet.call(4); await drive(near_, 5.0, 45.0); await pause.call(1.0); net._test_list.rpc(band(near_))
	else:      # Ben stands beside the road and watches Sam press the same ruts again
		fit({}); await at(near_[6][0], near_[6][1] + 9.0, near_[7][0], near_[7][1] + 9.0); await meet.call(4); await bot.until(func(): return net.has_meta("list"), 90.0); await pause.call(1.0); var q := alike(band(near_), net.get_meta("list", PackedFloat32Array())); tell.call("ruts pressed before our eyes end up the same", q[3] > 20 and q[1] < 0.025 and q[2] < 0.05, "%.2f m deep there, %.3f m off, %.0f%% missing" % [q[0], q[1], q[2] * 100.0])
	await meet.call(5); await pause.call(1.0); print("MUD2 DONE"); get_tree().quit()

## Pictures for checking the look: -- --wetpics=FOLDER   (add --only=name for just some)
var _dir := ""
func snap(nm: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	RenderingServer.render_loop_enabled = true; main.cam.fov = fov; main.cam.global_position = from; main.cam.look_at(to)
	for k in 3: await get_tree().process_frame; main.cam.global_position = from; main.cam.look_at(to)
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(_dir + "/" + nm + ".png"); print("shot ", nm); RenderingServer.render_loop_enabled = false      # drawing is slow here, so only draw what gets kept
func near(off: Vector3) -> Vector3:      # a spot beside the truck, never under the ground
	var p: Vector3 = main.truck.global_position + Basis(Vector3.UP, main.truck.global_rotation.y) * off; p.y = maxf(p.y, main.world.height(p.x, p.z) + main.world.mud.thick(p.x, p.z) + 0.5); return p
func go_on(path: Array, fast: float, secs_: float) -> void: await drive(path, fast, secs_); main.truck.throttle = 0.4
func pictures(dir: String) -> void:
	_dir = dir; var only := bot.arg("only"); var want := func(n: String) -> bool: return only == "" or n in only.split(",")
	var t: Truck
	main.menu._go(); bot.active = true; main.settings.fuel = false; main.hud.modulate.a = 0.0; main.hour = 10.5; main._daylight()
	var look := func(h: float) -> void: main.hour = h; main._daylight(); main.world.weather.dim(main.sun, main.sky, main.env)
	main.set_process(false); RenderingServer.render_loop_enabled = false; var road := trail(2, 58, 82)
	if want.call("mud"):
		fit({"lift": 1, "tires": 1}); t = main.truck; t.mode = 1; await at(road[0][0], road[0][1], road[1][0], road[1][1]); await go_on(road, 5.0, 11.0)
		var u := t.global_position + Vector3.UP * 0.4; await snap("mud_drive", near(Vector3(3.2, 1.3, 5.0)), u); await snap("mud_ruts", near(Vector3(-1.5, 2.6, 13.0)), near(Vector3(0, 0, 2)), 60.0); await snap("mud_side", near(Vector3(6.5, 1.2, -1.0)), u)
	if want.call("spin"):
		fit({}); t = main.truck; t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0; await secs(2.6); await snap("spin", near(Vector3(3.4, 1.0, 4.6)), t.global_position + Vector3.UP * 0.2); await snap("spin_side", near(Vector3(5.5, 0.9, 1.0)), t.global_position + Vector3.UP * 0.1)
	if want.call("bog"):
		fit({}); t = main.truck; t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0; await secs(7.0); await snap("bog", near(Vector3(4.2, 1.5, -4.6)), t.global_position + Vector3.UP * 0.2); await snap("bog_back", near(Vector3(-3.6, 1.6, 6.0)), t.global_position); await snap("bog_wheel", near(Vector3(-2.6, 0.6, 2.6)), near(Vector3(-0.8, -0.2, 1.2)), 45.0)
	if want.call("ford"):
		for f in [["Lakeshore Ford", "shallow", 5.5, 5.4], ["Lakeshore Ford", "deep", 5.0, 9.0], ["Muddy Creek Ford", "shallow", 5.0, 8.4]]:
			fit({"snorkel": 1, "lift": 1, "tires": 1}); t = main.truck; t.mode = 1; var p := ford(f[0], f[1]); await at(p[0][0], p[0][1], p[1][0], p[1][1]); var deep: float = 0.3 if f[1] == "shallow" else 1.1
			await drive(p, f[2], 30.0, -1.0, func() -> bool: return t.wheels[2].water > deep); t.throttle = 0.7; var nm: String = f[0].get_slice(" ", 0).to_lower() + "_" + f[1]; await snap(nm, near(Vector3(-5.5, 1.5, -4.5)), t.global_position); await snap(nm + "_back", near(Vector3(3.5, 2.4, 8.5)), t.global_position); idle()
	if want.call("creek"):
		fit({}); for q in [["muddy_above", Vector3(-528, 98, 74), Vector3(-544, 73, 99)], ["muddy_low", Vector3(-551, 77.5, 84), Vector3(-543, 73, 100)], ["cascade", Vector3(-538, 75, 95), Vector3(-560, 78, 82)], ["below_ford", Vector3(-505, 71, 100), Vector3(-530, 69, 104)], ["millers", Vector3(-322, 27, 214), Vector3(-306, 18, 196)], ["lakeshore_above", Vector3(-285, 28, 205), Vector3(-268, 12, 178)], ["flats", Vector3(-262, 17, 118), Vector3(-232, 11, 160)], ["shore", Vector3(-216, 14.5, 60), Vector3(-190, 11, 95)], ["creek_wild", Vector3(-400, 44, 168), Vector3(-425, 42, 164)]]:
			main.truck.place(q[2] + Vector3(0, -60, 0), 0.0); await get_tree().physics_frame; await snap(q[0], q[1], q[2], 62.0)
	if want.call("dirty"):
		fit({}); t = main.truck; main.wet.looks[t].dirt = 0.75; main.wet.looks[t].wheels = 1.0; await secs(1.0); main.wet.looks[t].dirt = 0.75; main.wet.looks[t].wheels = 1.0; await snap("dirty", near(Vector3(4.4, 1.3, -4.6)), t.global_position + Vector3.UP * 0.1, 48.0); await snap("dirty_back", near(Vector3(-4.6, 1.3, 4.4)), t.global_position + Vector3.UP * 0.1, 48.0)
	if want.call("rain"):
		fit({"tires": 1}); t = main.truck; main.world.weather.rain(1.0, true); look.call(14.0); t.mode = 1; await at(road[0][0], road[0][1], road[1][0], road[1][1]); await go_on(road, 5.0, 8.0); await snap("rain", near(Vector3(2.2, 2.4, 8.0)), t.global_position + Vector3.UP * 0.6, 62.0); await snap("rain_lake", Vector3(-216, 14.5, 60), Vector3(-190, 11.5, 95), 62.0)
	get_tree().quit()
