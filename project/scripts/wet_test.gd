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
	if only == "bog":
		fit({}); t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0
		for k in 16: await secs(0.5); print("BOGT ", k, " x %.1f v %.2f gear %d mud %.2f sink %.2f spin %.0f slip %.1f mu %.2f thick %.2f load %d com %s mass %d" % [t.global_position.x, t.speed(), t.gear, t.wheels[2].mud, t.wheels[2].sink, t.wheels[2].spin, t.wheels[2].slip, t.wheels[2].mu, t.wheels[2].thick, t.wheels[2].load, t.center_of_mass, t.mass])
		get_tree().quit(); return
	# ---------- mud
	fit({}); t.mode = 1; var road := trail(2, 58, 82); await at(road[0][0], road[0][1], road[1][0], road[1][1]); var r := await drive(road, 5.0, 45.0)
	ok("stock truck crosses medium mud with steady gas", r.done and not r.hint, "%.1f s, sank %.2f m, slowest %.1f m/s" % [r.time, r.sink, r.slow]); var here := t.global_position
	var mid: Vector3 = main.pt(2, 64); var deep := 0.0
	for k in 41: var q: Vector3 = mid + (main.pt(2, 65) - mid).cross(Vector3.UP).normalized() * (k - 20) * 0.1; deep = maxf(deep, mud.rut(q.x, q.z))
	ok("it leaves ruts", deep > 0.05, "%.2f m deep" % deep)
	fit({}); t.mode = 1; await at(-323, 39, -334, 42); t.throttle = 1.0; await secs(8.0); var stood := t.global_position; var hint: bool = main.wet.stuck; await secs(3.0); hint = hint or main.wet.stuck; var moved := t.global_position.distance_to(stood)
	print("BOG at ", t.global_position, " mud ", t.wheels.map(func(w): return [snappedf(w.mud, 0.01), snappedf(w.sink, 0.01), snappedf(w.spin, 0.1), w.kind]), " gear ", t.gear, " v ", t.speed(), " rpm ", t.rpm, " dead ", t.damage)
	ok("full wheelspin digs into the deep bog", moved < 0.5 and sink() > 0.3, "sank %.2f of %.2f m, moved %.2f m" % [sink(), t.wheels[0].mud, moved]); ok("a clear hint comes up", hint)
	idle(); var down := t.global_position; await secs(0.6); var tries := 0
	for k in 6:      # rock it: back up gently, then forward, then back, like the hint says
		tries += 1; t.throttle = 0.0; t.brake = 0.35; await secs(3.5); if t.global_position.distance_to(down) > 7.0: break
		t.brake = 0.0; t.throttle = 0.35; await secs(1.2)
	ok("easing off and backing up gets it out", t.global_position.distance_to(down) > 5.0, "%.1f m after %d tries" % [t.global_position.distance_to(down), tries]); idle()
	var far := []
	for q in [["2H stock", {}, 0], ["4H stock", {}, 1], ["4L stock", {}, 2], ["4L with level 3 tires", {"tires": 3}, 2]]:
		fit(q[1]); t.mode = q[2]; await at(-323, 39, -334, 42); var s0 := t.global_position; r = await drive(SOUP, 3.0, 22.0); far.append(t.global_position.distance_to(s0) + (40.0 - r.time if r.done else 0.0)); print("   %s: %.1f m in %.0f s, sank %.2f%s" % [q[0], t.global_position.distance_to(s0), r.time, r.sink, ", through" if r.done else ""])
	ok("low range and mud tires beat stock two wheel drive", far[3] > far[0] + 4.0 and far[3] >= far[1], str(far.map(func(x): return snappedf(x, 0.1))))
	fit({"winch": 1}); t.mode = 1; await at(-334, 42, -342, 42); t.throttle = 1.0; await secs(6.0); idle(); var got := t.winch_attach()
	if got: var l0 := t.global_position.distance_to(t.winch_point); t.winching = true; await secs(9.0); ok("the winch pulls it out", l0 - t.global_position.distance_to(t.winch_point) > 5.0, "%.1f m closer" % (l0 - t.global_position.distance_to(t.winch_point)))
	else: ok("the winch finds something in the bog", false)
	idle(); t.winch_on = false
	fit({}); mud.press(self, Vector3(-334, 0, 42), main.world.height(-334, 42) + 0.1); var c0 := mud.rut(-334, 42); await secs(20.0); ok("ruts stay", mud.rut(-334, 42) > c0 - 0.03 and c0 > 0.2, "%.2f, later %.2f m" % [c0, mud.rut(-334, 42)]); mud.rules.rut_minutes = 1.0; await secs(95.0); ok("and flow shut in the end", mud.rut(-334, 42) < 0.02, "%.2f m" % mud.rut(-334, 42)); mud.rules.rut_minutes = 15.0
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
	for k in 1000: mud._stamp(-334, 42 + k * 0.001, 0.3, 0.15)
	var u6 := Time.get_ticks_usec()
	print("COST on this PC: mud %.0f us a truck a tick, water %.0f, ruts check %.0f a tick, looks %.0f a frame, rut keeping %.0f a frame, one rut stamp %.0f" % [(u1 - u0) / 250.0, (u2 - u1) / 1000.0, (u3 - u2) / 200.0, (u4 - u3) / 200.0, (u5 - u4) / 200.0, (u6 - u5) / 1000.0])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()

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
