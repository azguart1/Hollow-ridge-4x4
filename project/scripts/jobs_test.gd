class_name JobsTest
extends Node
## Checks for the objectives and the money. test_driver.gd starts these: -- --jobs (alone), -- --jobs2=host and -- --jobs2=ADDRESS (two players).
var main
var bot: TestDriver
var who := ""
var ground: Ground

func ok(nm: String, good: bool, note := "") -> void: print("%sCHECK %s %s  %s" % [who, "ok  " if good else "FAIL", nm, note])
func ticks(n: int) -> void:
	for k in n: await get_tree().physics_frame
func secs(s: float) -> void: await ticks(int(s * 120.0))
func idle() -> void: var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false; t.winching = false
func put(p: Vector3, yaw := 0.0) -> void: idle(); main.truck.place(Vector3(p.x, main.world.height(p.x, p.z) + 0.9, p.z), yaw, main.world.normal(p.x, p.z))
func stop() -> void:
	var t: Truck = main.truck; idle(); t.handbrake = true; var n := 0
	while t.linear_velocity.length() > 0.3 and n < 600: t.brake = 0.5 if t.speed() > 1.0 else 0.0; await ticks(1); n += 1
	idle()

## Follow a list of points like a careful person would. Returns the seconds it took, or -1. `helps` counts the times it had to be put back.
var helps := 0
func drive(way: PackedVector3Array, near := 4.0, fast := 8.0, most := 900.0, rescue := true) -> float:
	var t: Truck = main.truck; var i := 1; var time := 0.0; var stuck := 0.0; var last := t.global_position; var back := 0.0; var tries := 0; helps = 0
	if way.size() < 2: return -1.0
	var goal := way[-1]
	while time < most:
		await get_tree().physics_frame; time += 1.0 / 120.0; var p := t.global_position
		if Vector2(goal.x - p.x, goal.z - p.z).length() < near: await stop(); return time
		while i < way.size() - 1 and Vector2(way[i].x - p.x, way[i].z - p.z).length() < 5.5: i += 1
		var loc := t.global_transform.affine_inverse() * way[i]; var turn := atan2(-loc.x, -loc.z); var v := t.speed()
		if back > 0.0:      # a three point turn when the way is behind us or we are stuck
			back -= 1.0 / 120.0; t.throttle = 0.0; t.brake = 0.7; t.steer_in = -signf(turn); continue
		if absf(turn) > 1.9 and absf(v) < 2.0: back = 1.6
		var bend := 0.0
		if i + 2 < way.size(): bend = (way[i + 1] - way[i]).angle_to(way[i + 2] - way[i + 1]) + absf(turn)
		var want := clampf(fast / (1.0 + bend * 2.2), 2.2, fast); t.steer_in = clampf(turn * 2.0, -1, 1)
		var up := (way[i].y - p.y) / maxf(Vector2(way[i].x - p.x, way[i].z - p.z).length(), 2.0); t.mode = 2 if up > 0.3 or stuck > 2.0 else 1
		if up > 0.3: want = maxf(want, 5.0)
		t.throttle = clampf((want - v) * 0.7 + 0.12 + maxf(up, 0.0), 0, 1) if v < want else 0.0; t.brake = clampf((v - want - 0.8) * 0.5, 0, 0.8) if v > 1.0 else 0.0
		stuck += 1.0 / 120.0
		if p.distance_to(last) > 2.5: last = p; stuck = 0.0
		if stuck > 5.0 and tries < 4 and t.global_basis.y.y > 0.5: tries += 1; stuck = 0.0; back = 2.0
		elif stuck > 5.0 or t.global_basis.y.y < 0.3:
			helps += 1; stuck = 0.0; tries = 0
			if not rescue: idle(); return -1.0
			var q := way[mini(i + 1, way.size() - 1)]; var d := q - way[maxi(i - 1, 0)]; put(q, atan2(-d.x, -d.z)); await ticks(30)
	idle(); return -1.0

func begin() -> void:
	bot.active = true; bot.set_physics_process(false); ground = main.jobs.ground if "jobs" in main else null
	if ground == null: ground = Ground.new(); ground.start(main.world); ground.finish()

## Drives to every hill spot in the data and says which can be climbed: -- --jobspots  (add --upg for a built truck, --list=x,z;x,z to try others)
func spots() -> void:
	begin(); main.new_game(); main.menu._go(); var built := bot.arg("upg") != ""; main.save.up = {"ridgeback": {"engine": 2, "tires": 2, "lift": 1, "lockers": 1} if built else {}}; main.respawn_truck(true); main.truck.locked = built
	var list := []
	for q in bot.arg("list").split(";"): list.append(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
	for m in list:
		var goal := ground.on(m.x, m.y); var way := ground.climb(ground.on(30, -119), goal)
		if way.size() < 5: print("SPOT %d,%d no way" % [m.x, m.y]); continue
		var from := maxi(way.size() - 60, 0); var part := way.slice(from); var d := part[1] - part[0]; var steepest := 0.0
		for i in range(2, part.size()): steepest = maxf(steepest, (part[i].y - part[i - 2].y) / Vector2(part[i].x - part[i - 2].x, part[i].z - part[i - 2].z).length())
		main.truck.damage = 0.0; main.truck.fuel = 1.0; put(part[0], atan2(-d.x, -d.z)); await ticks(90); var s := await drive(part, 4.0, 7.0, 240.0, false)
		print("SPOT %d,%d y %d  way %d m, last %d m  steepest %.2f  %s  damage %.2f" % [m.x, m.y, goal.y, Ground.length(way), Ground.length(part), steepest, "made it in %d s" % s if s > 0 else "stuck at %s" % main.truck.global_position.round(), main.truck.damage])
	get_tree().quit()

# ---------- everything, alone: -- --jobs   (--only=gen,rules,rescue,... runs parts, --seeds=N)
var jobs: Jobs
var paid := []                  # [what, seconds it took, par seconds, pay]
func want(part: String) -> bool: return bot.arg("only") == "" or part in bot.arg("only").split(",")
func fresh() -> void:
	main.new_game(); jobs.wipe(); jobs.quiet = true; main.save.kits = 3; main.save.cans = 3; main.hour = 9.0; main.settings.radio = 2; idle()
func wait_for(f: Callable, s: float) -> bool:
	for k in int(s * 120.0):
		if f.call(): return true
		await get_tree().physics_frame
	return f.call()
## An objective of one kind, found by trying seeds.
func make(type: String, kind := "", from := Vector3.INF, lo := 130.0, hi := 600.0) -> Dictionary:
	var rng := RandomNumberGenerator.new(); jobs._last = []
	for k in 400:
		rng.seed = 1000 + k; var j := jobs.offer(type, ground.on(30, -110) if from == Vector3.INF else from, lo, hi, rng)
		if not j.is_empty() and (kind == "" or j.kind == kind): return j
	return {}
func solo() -> void:
	jobs = main.jobs; begin(); main.menu._go(); fresh(); await bot.until(func(): return jobs.known(), 60.0); fresh()
	print("PLACES  " + "  ".join(jobs.stops.values().map(func(s): return "%s %d,%d" % [s.id, s.at.x, s.at.z])))
	if want("rules"): await rules()
	if want("gen"): await generate(int(bot.arg("seeds")) if bot.arg("seeds") != "" else 300)
	if want("stale"): await stale()
	for p in ["supply", "rescue", "tow", "trailer", "reach", "crew", "scout", "twist", "cargo"]:
		if want(p): fresh(); await call("play_" + p)
	table(); DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()

## 300 different worlds of objectives: every single one has to be somewhere sensible.
func generate(n: int) -> void:
	var rng := RandomNumberGenerator.new(); var bad := []; var types := {}; var kinds := {}; var repeats := 0; var empty := 0; var last := ""; var pay := [1e9, 0]; var par := [1e9, 0.0]; var far := [1e9, 0.0]; var slow := 0; var made := 0; var space := []
	main.net.haul.buy_for_test(); main.save.up = {"ridgeback": {"tires": 1, "lift": 1, "engine": 1}}; main.truck.up = main.save.up.ridgeback
	for s in n:
		rng.seed = s * 7919 + 3; main.hour = float(s % 24)
		if s % 6 == 0: jobs.wipe(); jobs._last = []; last = ""
		var from: Vector3 = [ground.on(30, -110), jobs.stops.values()[s % jobs.stops.size()].at, main.pt(s % 6, 30 + s * 13 % (main.world.data.trails[s % 6].pts.size() - 40))][s % 3]
		var t0 := Time.get_ticks_usec(); var j := jobs.fresh_one(rng, from); slow = maxi(slow, Time.get_ticks_usec() - t0)
		if j.is_empty(): empty += 1; continue
		made += 1; var L := jobs.of(j); var p := Jobs.vec(j.at); var why := []; types[j.type] = types.get(j.type, 0) + 1; kinds[j.kind] = kinds.get(j.kind, 0) + 1
		if j.type == last: repeats += 1
		last = j.type
		if j.type != "twist":
			if main.world.water_depth(p) > 0.05: why.append("in water")
			if absf(p.y - main.world.height(p.x, p.z)) > 0.3 and j.type != "crew": why.append("not on the ground")
			if j.type == "reach":
				if ground.climb(from, p).size() < 2: why.append("no way up")
			elif not ground.reach(p): why.append("cannot be reached")
			elif ground.route(ground.on(30, -110), p).size() < 2: why.append("no route from camp")
			if ground.steep(p) > 0.36: why.append("too steep %.2f" % ground.steep(p))
			if j.type != "side" and not ground.clear(p, 1.9): why.append("something is in the way")
			var d := Jobs.flat(p, from); far = [minf(far[0], d), maxf(far[1], d)]
			if d < 50.0 or d > 1700.0: why.append("%d m away" % d)
			for o in jobs.open(): if o.type != "twist" and Jobs.flat(jobs.of(o).spot(o), L.spot(j)) < 60.0 and j.type != "supply" and o.type != "supply": why.append("on top of another")
		if j.to != j.at and j.type in ["rescue", "supply"]: if not ground.reach(Jobs.vec(j.to)) or not ground.clear(Jobs.vec(j.to), 3.0): why.append("bad place to bring it")
		var q := jobs.quote(j); pay = [minf(pay[0], q), maxf(pay[1], q)]; par = [minf(par[0], j.par), maxf(par[1], j.par)]
		if q < 100 or q > 7000: why.append("pays $%d" % q)
		if j.par < 0.5 or j.par > 30.0: why.append("par %.1f min" % j.par)
		if L.title(j) == "" or L.goal(j) == "" or "{" in jobs.words(j, L.calls(j)[j.seed % L.calls(j).size()]): why.append("words: %s" % jobs.words(j, L.calls(j)[0]))
		var again := JobLibrary.clean(JSON.parse_string(JSON.stringify(j))); if again.is_empty(): why.append("does not survive a save")
		if s < 14: print("   %-9s %-34s %4d m  par %4.1f min  $%d   \"%s\"" % [j.type, L.title(j), Jobs.flat(L.spot(j), from), j.par, q, jobs.words(j, L.calls(j)[j.seed % L.calls(j).size()])])
		if why.size() > 0: bad.append("seed %d %s %s: %s" % [s, j.type, p.round(), ", ".join(why)])
		jobs.add(j, false)
		if s % 6 == 5: await ticks(2)
	ok("%d seeds: every objective makes sense" % n, bad.is_empty() and made > n * 0.97, "%d made, %d found nothing. %s" % [made, empty, str(bad.slice(0, 8))])
	ok("never the same type twice in a row", repeats == 0); ok("all types come up", types.size() == JobLibrary.TYPES.size(), str(types)); print("   kinds ", kinds)
	print("   pay $%d to $%d, par %.1f to %.1f min, %d to %d m away, slowest one took %.0f ms" % [pay[0], pay[1], par[0], par[1], far[0], far[1], slow / 1000.0]); jobs.wipe(); await ticks(3); space.clear()

## Money sums, saves and the odd things a message could hold.
func rules() -> void:
	var s: Dictionary = main.fresh(); ok("something new pays 25% more, the same place half", Pay.freshness(s, "supply", "a") == 1.25 and is_equal_approx(Pay.sum(10, 1, [], 2, 1.0), 700))
	Pay.book(s, 5, "supply", "a", 100); ok("then the ordinary rate", Pay.freshness(s, "supply", "b") == 1.0 and Pay.freshness(s, "rescue", "b") == 1.25 and Pay.freshness(s, "rescue", "a") == 0.5)
	Pay.book(s, 6, "rescue", "c", 100); Pay.book(s, 7, "reach", "d", 100); ok("two other things make it fresh again", Pay.freshness(s, "supply", "a") == 1.25)
	ok("conditions add up and stop at 50%", is_equal_approx(Pay.extra(["night", "no_winch"]), 0.35) and is_equal_approx(Pay.extra(["night", "no_winch", "trailer"]), 0.5)); ok("bronze pays 60%", Pay.sum(10, 1, [], 0, 1.0) in [400, 450])
	for k in 30: Pay.book(s, 100 + k, "supply", "x%d" % k, 0)
	ok("the last 20 paid jobs are remembered", s.paid.size() == 20 and Pay.was_paid(s, 129) and not Pay.was_paid(s, 5)); ok("helping adds 10%, at most $150", Pay.help(1000) == 100 and Pay.help(5000) == 150)
	# pay per par minute, best case against best case
	var per := []; for k in 4: per.append(Pay.rate(k + 1))
	ok("harder work always pays more per par minute, up to four times", per[0] < per[1] and per[1] < per[2] and per[2] < per[3] and per[3] / per[0] < 4.0, "%d to %d $ a minute" % [per[0], per[3]])
	print("PAY TABLE, trails: gold, nothing special"); for t in main.world.data.trails.size(): var i: Dictionary = main.world.data.trails[t]; var pm := Pay.trail_par(main.world, t); print("   %-15s %s  par %4.1f min   normal $%d   first gold $%d   again right away $%d" % [i.name, "*".repeat(int(i.stars)), pm, Pay.sum(pm, int(i.stars), [], 2, 1.0), Pay.trail(main.world, main.fresh(), t, 3), Pay.sum(pm, int(i.stars), [], 2, 0.5)])
	# a save from before all this
	var old := {"money": 5400, "truck": "xj", "owned": ["ridgeback", "xj"], "up": {"xj": {"tires": 2}}, "paint": {"xj": 3}, "found": ["Fire Lookout"], "crates": [3, 7], "trails": {"Timber Run": {"medal": 3, "time": 131.0}, "Muddy Creek": {"medal": 1, "time": 200.0}}, "damage": 0.2, "hour": 14.0, "kits": 2, "cans": 0, "fuel": {"xj": 0.5}, "trailer": {}, "parked": {}}
	FileAccess.open(main.path(0), FileAccess.WRITE).store_string(JSON.stringify(old)); main._load(); var n: Dictionary = main.save; ok("an old save keeps everything", int(n.money) == 5400 and n.truck == "xj" and n.owned.size() == 2 and int(n.up.xj.tires) == 1 and int(n.have.xj.tires) == 2 and n.found.size() == 1 and n.crates.size() == 2 and int(n.trails["Timber Run"].medal) == 3 and int(n.kits) == 2 and n.board == [] and n.paid == [])
	ok("medals it already has count as claimed", Pay.trail_first(n, "Timber Run", 2, 3) == 0 and Pay.trail_first(n, "Muddy Creek", 2, 2) == 0 and Pay.trail_first(n, "Muddy Creek", 2, 3) == 250 and Pay.trail_first(n, "Ridge Line", 3, 3) == 1700)
	bot.active = false; main.respawn_truck(true); jobs.load_board(); main.store(); main._load(); bot.active = true; ok("and it saves and loads again", int(main.save.money) == 5400 and main.save.found.size() == 1)
	FileAccess.open(main.path(0), FileAccess.WRITE).store_string(JSON.stringify({"money": 10, "recent": "junk", "paid": 4, "board": {"a": 1}, "jobs": []})); main._load(); ok("damaged new keys are ignored", main.save.recent == [] and main.save.paid == [] and main.save.board == [] and int(main.save.money) == 10)
	# junk from the network
	var good := make("supply"); var junk := [null, 7, {}, [], {"type": "supply"}, {"type": "nope", "id": 1}]
	for k in good: var d := good.duplicate(true); d[k] = {"a": 1} if k != "data" else 5; if not k in ["kind", "from", "dest", "assist", "done", "who", "eyes", "conds", "age"]: junk.append(d)
	for q in [["at", [1, 2]], ["at", [INF, 0, 0]], ["at", [5000, 0, 0]], ["par", NAN], ["id", -4], ["data", {"cargo": "nope", "cond": 1.0, "bits": []}], ["data", {"cargo": good.data.cargo, "cond": 1.0, "bits": [[0, 1]]}]]: var d := good.duplicate(true); d[q[0]] = q[1]; junk.append(d)
	ok("%d broken objectives are refused, a good one is not" % junk.size(), junk.all(func(d): return JobLibrary.clean(d).is_empty()) and not JobLibrary.clean(good).is_empty())
	var truck0: Truck = main.truck; ok("radio can be switched off", int(main.settings.radio) == 2 and truck0 != null); fresh()

func stale() -> void:
	fresh(); jobs.quiet = false; jobs._next = 0.0; put(ground.on(60, -118)); await secs(12.0); ok("the first one comes quickly", jobs.open().size() >= 1); await wait_for(func(): return jobs.open().size() >= int(JobLibrary.BOARD.live), 200.0)
	var B: Dictionary = JobLibrary.BOARD; var n := jobs.open().size(); ok("there is always a handful going on", n == int(B.live), "%d" % n); ok("something is within %d m" % int(B.near), jobs.open().any(func(j): return j.type != "twist" and Jobs.flat(jobs.of(j).spot(j), main.truck.global_position) < B.near), str(jobs.open().map(func(j): return "%s %d m" % [j.type, Jobs.flat(jobs.of(j).spot(j), main.truck.global_position)])))
	var had := jobs.open().map(func(j): return j.id); jobs.tracked = 0; jobs.track(had[0]); jobs.now += float(B.stale) + 5.0
	for j in jobs.board: if Jobs.flat(jobs.of(j).spot(j), main.truck.global_position) < 200.0: print("   close by, so kept: ", j.type)
	await secs(1.0); var now_ := jobs.open().map(func(j): return j.id); ok("stale ones go, the one we follow stays", had[0] in now_ and now_.size() < n, "%d left of %d" % [had.filter(func(i): return i in now_).size(), n]); await wait_for(func(): return jobs.open().size() >= int(B.live), 200.0); ok("and new ones take their place", jobs.open().size() == int(B.live))
	# drive off to the far end of the map: something comes up over there
	put(ground.on(670, 640)); await wait_for(func(): return jobs.open().any(func(j): return j.type != "twist" and Jobs.flat(jobs.of(j).spot(j), main.truck.global_position) < B.near), 100.0); ok("something turns up near you wherever you go", jobs.open().any(func(j): return j.type != "twist" and Jobs.flat(jobs.of(j).spot(j), main.truck.global_position) < B.near))
	# the list and a load survive a save
	var ids := jobs.open().map(func(j): return j.id); main.save.board = JSON.parse_string(JSON.stringify(jobs.keep())); jobs.load_board(); ok("the list survives saving and loading", jobs.open().map(func(j): return j.id) == ids, "%d of %d" % [jobs.open().size(), ids.size()])

# ---------- playing them
## Remember what a job paid and how long it took a careful test driver.
func started(j: Dictionary) -> Dictionary: jobs.add(j); jobs.track(j.id); return {"money": int(main.save.earned), "j": j, "frame": Engine.get_physics_frames(), "say": jobs.of(j).title(j)}
func done(what: String, s: Dictionary, good := true) -> void:
	var pay := int(main.save.earned) - int(s.money); var took := (Engine.get_physics_frames() - int(s.frame)) / 120.0; ok("%s: %s" % [what, s.say], good and pay > 0 and s.j.done, "took %d s, par %d s, +$%d, put back %d times" % [took, s.j.par * 60.0, pay, helps]); paid.append([what + ": " + s.say, took, s.j.par * 60.0, pay])
func to(p: Vector3, near := 5.0, fast := 8.0) -> bool: return await drive(ground.route(main.truck.global_position, p), near, fast) >= 0.0
func play_supply() -> void:
	for q in ["food", "eggs", "drums", "canoe"]:
		fresh(); var j := make("supply", q); if j.is_empty(): ok("a %s run exists" % q, false); continue
		var s := started(j); await to(Jobs.vec(j.at)); ok("%s: told what it pays before taking it" % q, "$" in jobs.hint(), jobs.hint()); var m0: float = main.truck.mass; jobs.press(); await secs(1.5); ok("%s is aboard and weighs something" % q, jobs.of(j).mine_(j) == j.data.bits.size() and main.truck.mass > m0 + 10.0, "%d kg more" % (main.truck.mass - m0)); await to(Jobs.vec(j.to), 6.0, 7.0); jobs.press(); await secs(1.0)
		if not j.done: print("   lost some on the way, hands in the rest: ", jobs.of(j).home(j), " of ", j.data.bits.size()); jobs.press(); await secs(1.0)
		done("supply", s, main.truck.load_kg == 0.0)
func play_cargo() -> void:
	var j := make("supply", "food"); jobs.add(j); put(Jobs.vec(j.at)); await secs(1.5); jobs.press(); await secs(1.0); var L := jobs.of(j); jobs.hit(7.0); await secs(1.0); ok("a hard hit throws a piece off", L.mine_(j) == j.data.bits.size() - 1 and L.loose(j).size() == 1 and j.data.cond < 1.0, "%d on board, %d%% intact" % [L.mine_(j), j.data.cond * 100]); put(main.truck.global_position); await secs(1.0); ok("it lies where it can be fetched", not jobs.at_hand().is_empty() and "fell off" in jobs.hint(), jobs.hint()); jobs.press(); await secs(1.0); ok("and goes back on", L.mine_(j) == j.data.bits.size())
	main.truck.move_to = Transform3D(Basis(Vector3.BACK, PI), main.truck.global_position + Vector3.UP * 1.5); await secs(3.0); ok("rolling over drops the whole load", L.mine_(j) == 0, "%d left" % L.mine_(j)); main.recover(); await secs(1.5); jobs.press(); await secs(0.5); var got: int = L.mine_(j)
	var b: Array = j.data.bits; b[0] = [0] + Jobs.arr(ground.on(j.at[0] + 14.0, j.at[2])); put(Jobs.vec(j.to)); await secs(1.5); jobs.press(); await secs(0.5); ok("handing in without one piece is possible", got > 0 and not j.done and "hand in" in jobs.hint(), jobs.hint()); var m := int(main.save.money); jobs.press(); await secs(0.5); ok("and pays less", j.done and int(main.save.money) > m, "+$%d" % (int(main.save.money) - m))
	# a load in the back is still there after a save
	fresh(); j = make("supply", "firewood"); jobs.add(j); put(Jobs.vec(j.at)); await secs(1.5); jobs.press(); await secs(0.5); main.save.board = JSON.parse_string(JSON.stringify(jobs.keep())); jobs.load_board(); await secs(0.3); var j2 := jobs.job(j.id); ok("a load survives saving and loading", not j2.is_empty() and jobs.of(j2).mine_(j2) == 5 and main.truck.load_kg > 100.0)
	fresh(); ok("no trailer cargo without a trailer", make("supply", "timber").is_empty()); main.net.haul.buy_for_test(); j = make("supply", "timber"); jobs.add(j); put(Jobs.vec(j.at)); await secs(1.5); ok("trailer cargo says it needs one", "trailer" in jobs.hint(), jobs.hint()); jobs.press(); await secs(0.3); ok("and will not go on the truck", jobs.of(j).mine_(j) == 0); main.net.haul.mine.follow(main.truck); await secs(3.0); var kg: float = main.net.haul.mine.mass; jobs.press(); await secs(1.0); ok("timber goes on the trailer", main.net.haul.mine.mass > kg + 800 and jobs.of(j).mine_(j) == 1, "%d kg" % main.net.haul.mine.mass)
	var way := ground.route(main.truck.global_position, Jobs.vec(j.to)); var last := way.slice(maxi(way.size() - 25, 0)); var d := last[1] - last[0]; put(last[0], atan2(-d.x, -d.z)); await secs(2.5); var m1 := int(main.save.money); await drive(last, 8.0, 4.0, 240.0); jobs.press(); await secs(1.0); ok("and is delivered with it", j.done and int(main.save.money) > m1, "+$%d" % (int(main.save.money) - m1))
func use(fix: bool, s: float) -> void:
	for k in int(s * 120): main.upkeep.step(1.0 / 120, fix, not fix); await ticks(1)
	main.upkeep.step(0.0, false, false)
## Pull with whichever end the rope is on.
func tug(j: Dictionary, s: float) -> void:
	var t: Truck = main.truck; t.mode = 2; var n := 0
	while n < s * 120 and not j.done and t.hook != 0:
		var back: bool = t.hook_from.z < 0.0; t.throttle = 0.0 if back else 0.75; t.brake = 0.75 if back else 0.0; await ticks(1); n += 1
	await stop(); t.mode = 1
func play_rescue() -> void:
	for q in ["rolled", "stuck", "fuel", "dead"]:
		fresh(); main.save.up = {}; var j := make("rescue", q); if j.is_empty(): ok("a %s rescue exists" % q, false); continue
		var s := started(j); var v: Victim = jobs.victims[j.data.vic]; ok("%s: only a search circle at first" % q, jobs.of(j).circle(j) > 0.0 and Jobs.flat(jobs.of(j).spot(j), v.global_position) < jobs.of(j).circle(j)); await secs(4.0)
		var state := v.global_basis.y.y; await to(v.global_position, 7.5 if q in ["rolled", "stuck"] else 5.0, 7.0); await secs(0.5); ok("%s: found, and told what to do and what it pays" % q, j.data.found and "$" in jobs.hint(), jobs.hint())
		match q:
			"rolled", "stuck":
				ok("%s: it is %s" % [q, q], (state < 0.45) == (q == "rolled"), "up %.2f" % state)
				for k in 4:
					if j.done: break
					ok("%s: strap goes on, without a winch" % q, main.net.crew.hook(main.truck)) if k == 0 else main.net.crew.hook(main.truck); await tug(j, 14.0)
				main.net.crew.let_go(main.truck)
			"fuel": await use(false, 3.3); await secs(1.5)
			"dead": await use(true, 4.4); await secs(1.5)
		await secs(1.0); done("rescue", s, v.global_basis.y.y > 0.7); if q in ["fuel", "dead"]: ok("%s: the kit or can comes back with the pay" % q, int(main.save.kits) == 3 and int(main.save.cans) == 3)
	fresh(); main.save.up = {"ridgeback": {"winch": 1}}; main.respawn_truck(true); var j := make("rescue", "rolled"); jobs.add(j); var v: Victim = jobs.victims[j.data.vic]; var a := randf() * TAU; var p := v.global_position + Vector3(cos(a), 0, sin(a)) * 13.0; put(p, atan2(p.x - v.global_position.x, p.z - v.global_position.z)); await secs(4.0); var on: bool = main.net.crew.hook(main.truck); main.truck.winching = true; await wait_for(func(): return j.done, 25.0); ok("a winch rights it too", on and main.net.crew.reel and j.done, "up %.2f" % v.global_basis.y.y)
	idle(); main.net.crew.let_go(main.truck); put(v.global_position + Vector3(9, 0, 0)); await secs(6.0); ok("it stands still afterwards", v.linear_velocity.length() < 0.1); put(ground.on(60, -118)); jobs.now += 5.0; await secs(3.0); ok("and is gone when nobody is near", jobs.job(j.id).is_empty() and jobs.victims.is_empty() or Jobs.flat(Jobs.vec(j.at), main.truck.global_position) < 130.0)
func play_tow() -> void:
	var best := {}; var short := 1e9; var rng := RandomNumberGenerator.new()
	for k in 60:
		rng.seed = k; var c := jobs.offer("rescue", ground.on(30, -110), 130.0, 600.0, rng)
		if not c.is_empty() and c.kind == "tow": var l := Ground.length(ground.route(Jobs.vec(c.at), Jobs.vec(c.to))); if l < short: short = l; best = c
	var j := best; var s := started(j); var v: Victim = jobs.victims[j.data.vic]; await secs(3.0); var way := ground.route(v.global_position, Jobs.vec(j.to)); var front := way[mini(2, way.size() - 1)]
	await to(front, 3.0, 6.0); var d := way[3] - way[2]; put(front, atan2(-d.x, -d.z)); await secs(1.0); ok("tow: strap goes on", main.net.crew.hook(main.truck)); main.truck.mode = 2; var hook_: int = main.truck.hook; await drive(way.slice(2), 5.0, 4.5, 400.0); await secs(2.0)
	ok("tow: it came along on the strap", hook_ == j.data.vic and Jobs.flat(v.global_position, Jobs.vec(j.to)) < 20.0, "%d m by strap, %d m from the drop" % [short, Jobs.flat(v.global_position, Jobs.vec(j.to))]); await secs(1.5); done("rescue", s)
func play_trailer() -> void:
	main.net.haul.buy_for_test(); var h: Haul = main.net.haul; var j := make("rescue", "tow"); var s := started(j); var v: Victim = jobs.victims[j.data.vic]; await secs(3.0); var t: Truck = main.truck
	var way := ground.route(v.global_position, Jobs.vec(j.to)); var yaw := v.global_rotation.y; var p := v.global_position - v.global_basis.z * 15.0; put(p, yaw); await secs(0.2); h.mine.follow(t); await secs(4.0); h.press(KEY_J); await secs(3.0)
	ok("trailer: offers to winch it aboard", h._to_board() == v and "aboard" in h._hint(), h._hint() + "  %s" % (h.mine.global_transform.affine_inverse() * v.global_position)); h.press(KEY_K); await secs(1.0); ok("trailer: it is on its way up", h.held_by(v) == h.mine and v.riding); await secs(6.0); ok("trailer: up and strapped down", h.mine.straps != null and (h.mine.global_transform.affine_inverse() * v.global_transform).origin.distance_to(h.mine.off.origin) < 0.05 and h.mine.mass > 2500.0, "%d kg" % h.mine.mass); h.press(KEY_J); await secs(2.0)
	way = ground.route(t.global_position, Jobs.vec(j.to)); var last := way.slice(maxi(way.size() - 30, 0)); var d := last[1] - last[0]; if way.size() > 30: put(last[0], atan2(-d.x, -d.z)); h.mine.follow(t); await secs(3.0)
	await drive(last, 6.0, 4.5, 300.0); await secs(2.0); done("rescue on a trailer", s, h.held_by(v) == h.mine); ok("trailer: says how to let it off", "ramps" in jobs.hint(), jobs.hint()); h.press(KEY_J); await secs(9.0); ok("trailer: it rolls off by itself", h.mine.load == 0 and not v.riding and not v.freeze or v.linear_velocity.length() < 0.2, "load %d, %.1f m behind" % [h.mine.load, (h.mine.global_transform.affine_inverse() * v.global_position).z]); await secs(3.0); ok("trailer: and stands on its wheels", v.global_basis.y.y > 0.9 and v.global_position.y - main.world.height(v.global_position.x, v.global_position.z) < 1.2, "up %.2f" % v.global_basis.y.y)
func play_reach() -> void:
	for q in ["campknoll", "lakeview"]:
		fresh(); var j := make("reach", q, Vector3.INF, 50.0, 1400.0); if j.is_empty(): ok("flag spot %s comes up" % q, false); continue
		var s := started(j); await drive(ground.climb(main.truck.global_position, Jobs.vec(j.at)), 3.5, 7.5); ok("%s: offers to plant the flag" % q, "flag" in jobs.hint(), jobs.hint()); jobs.press(); await secs(1.0); done("reach", s, "campknoll" != q or main.save.flags == ["campknoll"])
	fresh(); var a := make("reach", "campknoll", Vector3.INF, 50.0, 1400.0); jobs.add(a); put(Jobs.vec(a.at) + Vector3(9, 0, 0)); jobs.took(a, 1); await secs(1.0); var full := jobs.quote(a); main.recover(); await secs(1.0); ok("a recovery costs a grade", jobs.quote(a) < full, "$%d, was $%d" % [jobs.quote(a), full])
func play_crew() -> void:
	var j := make("crew", "", Vector3.INF, 60.0, 700.0); var s := started(j); await to(Jobs.vec(j.at), 14.0, 7.0); var h = jobs.of(j).the_log(j); var l := jobs.hazards.node(h); await secs(1.0); ok("log: lies across the trail", not jobs.hazards.is_clear(h), jobs.hint())
	if jobs.hazards.real_logs():      # hook it from beside the trail and drag it off
		for k in 6:
			if j.done: break
			var d: Vector3 = main.pt(j.data.trail, j.data.i + 1) - main.pt(j.data.trail, j.data.i - 1); d.y = 0; var side := d.normalized().cross(Vector3.UP) * (1.0 if k % 2 == 0 else -1.0); put(l.global_position + side * 7.0, atan2(-side.x, -side.z)); await secs(1.5); var on: bool = main.world.obstacles.hook(main.truck); print("   strap on: ", on); main.truck.mode = 2
			for n in 900: main.truck.throttle = 0.6 if main.truck.speed() < 2.5 else 0.0; await ticks(1); if j.done: break
			main.world.obstacles.let_go(); await stop()
	for k in 6 if not jobs.hazards.real_logs() else 0:
		if j.done: break
		# push it off sideways, along its own length, from whichever side of the trail is easier
		var tr: int = j.data.trail; var side: Vector3 = l.global_basis.x * (1.0 if k % 2 == 0 else -1.0); side.y = 0; var d := -side.normalized(); var from: Vector3 = l.global_position - d * 8.5; put(from, atan2(-d.x, -d.z)); await secs(0.8); main.truck.mode = 2
		for n in 480: main.truck.throttle = 0.5 if main.truck.speed() < 2.5 else 0.0; await ticks(1); if j.done: break
		if not j.done: print("   log at ", l.global_position.round(), " across ", snappedf(l.global_basis.x.dot(d), 0.01), " clear ", l.is_clear(), " truck ", main.truck.global_position.round(), " trail ", main.pt(tr, j.data.i).round(), " vel ", snappedf(main.truck.speed(), 0.1), " mass ", l.mass, " layer ", l.collision_layer)
		await stop()
	await secs(1.5); done("trail crew", s)
func play_scout() -> void:
	for q in [["day", 11.0], ["night", 18.5]]:
		fresh(); main.hour = q[1]; var j := make("scout", q[0]); if j.is_empty(): ok("a %s photo comes up" % q[0], false); continue
		var s := started(j); await to(Jobs.vec(j.at)); main.hour = 19.4 if q[0] == "night" else 9.0; ok("%s photo: says when to come if it is not time" % q[0], "not right" in jobs.hint(), jobs.hint()); jobs.press(); await secs(0.3); ok("and takes no picture", not j.done); main.hour = 21.2 if q[0] == "night" else 12.0; jobs.press(); await secs(0.6); done("photo", s)
func play_twist() -> void:
	for q in ["no_winch", "night", "heavy_load"]:
		fresh(); var j := {}
		for k in 300:
			var r := RandomNumberGenerator.new(); r.seed = k; var c := jobs.offer("twist", Vector3.ZERO, 0, 0, r)
			if not c.is_empty() and c.kind == q and c.dest == ("Lakeshore Loop" if q == "reverse" else "Timber Run"): j = c; break
		var s := started(j); var tr: int = j.data.trail; main.rev = q == "reverse"; var a: Vector3 = main.rp(tr, 12); var b: Vector3 = main.rp(tr, 14); main.rev = false; put(a, atan2(-(b.x - a.x), -(b.z - a.z))); await secs(1.0); var near: int = main.near_start()
		ok("%s: can be started from there" % q, near == tr or Jobs.flat(main.starts[tr], a) < 30.0 and q != "reverse", jobs.start_line(tr)); main.begin_trail(tr, jobs.twist_for(tr, jobs.me())); await secs(0.5); ok("%s: the trail starts with the twist" % q, main.twist == q and (q != "night" or jobs.is_night()) and (q != "heavy_load" or main.truck.load_kg > 400.0))
		var way := PackedVector3Array(); for i in range(12, main.world.data.trails[tr].pts.size()): way.append(main.rp(tr, i))
		await drive(way, 3.0, 8.5, 700.0, true) if main.trail >= 0 else null; await secs(1.0); s.j.done = main.trail < 0; done("trail", s, main.trail < 0 and jobs.open().is_empty() and main.truck.load_kg == 0.0)
	fresh(); await both_ways()
	fresh(); var m0 := int(main.save.money); main.begin_trail(1); main.end_trail(); ok("leaving a trail pays nothing", int(main.save.money) == m0)
## A big trail is done when both ways are driven. From its far end it starts the other way by itself.
func both_ways() -> void:
	var W: World = main.world; var t := 1; var i: Dictionary = W.data.trails[t]; var n: int = i.pts.size(); var name_: String = i.name; main.save.trails = {}; main.save.recent = []; var clean: Dictionary = main.save.duplicate(true)
	var plain := Pay.sum(Pay.trail_par(W, t), int(i.stars), [], 2, 1.25, 700); var on := Pay.trail(W, clean, t, 3); var back := Pay.trail(W, clean, t, 3, ["reverse"]); ok("the right way pays 70% of before, the other 50%", absf(on - plain * 0.7) <= 50 and absf(back - plain * 0.5) <= 50, "$%d before, $%d and $%d" % [plain, on, back])
	put(main.pt(t, n - 5), 0.0); await secs(0.5); ok("at its far end the trail is offered the other way", main.near_start() == t and main.how_here(t) == "reverse" and "other way" in jobs.start_line(t) and "$%d" % Pay.trail(W, main.save, t, 3, ["reverse"] + jobs.sky_conds()) in jobs.start_line(t), jobs.start_line(t)); put(main.starts[t], 0.0); await secs(0.3); ok("at its board as always", main.near_start() == t and main.how_here(t) == "", jobs.start_line(t))
	for back_ in [false, true]:
		var m := int(main.save.money); var say := Pay.trail(W, main.save, t, 3, (["reverse"] if back_ else []) + jobs.sky_conds()); main.begin_trail(t, "reverse" if back_ else ""); var first_: Vector3 = main.rp(t, main.gates[0]); ok("the gates run %s" % ("back" if back_ else "on"), first_.distance_to(main.pt(t, n - 1 if back_ else 0)) < first_.distance_to(main.pt(t, 0 if back_ else n - 1)))
		for g in main.gates.duplicate(): main.truck.place(main.rp(t, g) + Vector3.UP, 0.0); await secs(0.1)
		await secs(0.3); ok("it pays what it said", main.trail < 0 and int(main.save.money) - m == say, "$%d of $%d" % [int(main.save.money) - m, say]); ok("done both ways only after the second", Pay.both_done(main.save, name_) == back_ and Pay.medal_of(main.save, name_, back_) > 0)
	var old := {"trails": {name_: {"medal": 3, "time": 100.0}}}; ok("a medal from before counts for the way from the board", Pay.medal_of(old, name_, false) == 3 and Pay.medal_of(old, name_, true) == 0 and Pay.trail_first(old, name_, 2, 3, true) == 700)
	print("BOTH WAYS, big trails"); for q in W.data.trails.size(): var a: Dictionary = W.data.trails[q]; print("   %-15s stars %d  climbs %3d / %3d m   %d%% and %d%%   $%d + $%d" % [a.name, int(a.stars), Pay.climb(a.pts).x, Pay.climb(a.pts).y, Pay.trail_way(W, q, false) * 100, Pay.trail_way(W, q, true) * 100, Pay.trail(W, clean, q, 3), Pay.trail(W, clean, q, 3, ["reverse"])])
	main.save.sides = {}; main.save.ways = {}; print("BOTH WAYS, side trails"); var S: SideTrails = main.side; for q in S.list.size(): var c := Pay.climb(S.list[q].pts); print("   %-18s stars %d  climbs %3d / %3d m   %d%% and %d%%   $%d + $%d" % [S.list[q].name, int(S.list[q].stars), c.x, c.y, S.part(q, 1) * 100, S.part(q, -1) * 100, S.worth(q, 1), S.worth(q, -1)])
func table() -> void:
	if paid.is_empty(): return
	print("WHAT A CAREFUL TEST DRIVER EARNED (includes first time bonuses)"); var t := 0.0; var m := 0; var pt := 0.0
	for p in paid: print("   %-48s %4d s   par %4d s   $%d" % p); t += p[1]; m += p[3]; pt += p[2]
	print("   together %d minutes, par %d, $%d: about $%d every 10 minutes" % [t / 60.0, pt / 60.0, m, m / t * 600.0])

# ---------- pictures: -- --jobpics=FOLDER   (--only=NAME,... for some of them)
func pictures(dir: String) -> void:
	RenderingServer.render_loop_enabled = false      # only the pictures themselves are drawn, or this takes hours without a graphics card
	jobs = main.jobs; begin(); main.menu._go(); main.new_game(); jobs.quiet = true; await bot.until(func(): return jobs.known(), 60.0); main.hud._left = 0.0
	var one := func(nm: String) -> bool: return bot.arg("only") == "" or nm in bot.arg("only").split(",")
	var snap := func(nm: String) -> void:
		await get_tree().process_frame; RenderingServer.render_loop_enabled = true
		for k in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); RenderingServer.render_loop_enabled = false; print("shot ", nm)
	## A picture from outside: the camera stands at `off` from p. With hud the screen text stays on.
	var look := func(nm: String, p: Vector3, off: Vector3, hud := false, up := 0.8) -> void:
		main.hud.modulate.a = 1.0 if hud else 0.0; for k in 3: await get_tree().process_frame
		main.set_process(false); var c: Camera3D = main.cam; c.fov = 50; c.global_position = p + off; c.global_position.y = maxf(c.global_position.y, main.world.height(c.global_position.x, c.global_position.z) + 0.8); c.look_at(p + Vector3.UP * up); await snap.call(nm); main.set_process(true); main.hud.modulate.a = 1.0
	## A picture as the player sees it, camera behind the truck turned by yaw.
	var play := func(nm: String, yaw := 0.0) -> void:
		for k in 50: main.cam_yaw = yaw; main.cam_idle = 0.0; await get_tree().physics_frame
		main.cam_pos = main.truck.global_position + main.truck.global_basis.z.rotated(Vector3.UP, yaw) * 7.2 + Vector3.UP * 2.6
		for k in 12: main.cam_yaw = yaw; main.cam_idle = 0.0; await get_tree().process_frame
		await snap.call(nm)
	var clean_ := func() -> void: jobs.wipe(); main.save.money = 1850; main.hud._left = 0.0; main.waypoint = null; main.hour = 10.0; idle(); await secs(0.2)
	if one.call("rescue"):
		await clean_.call(); var j := make("rescue", "rolled"); jobs.add(j); var v: Victim = jobs.victims[j.data.vic]; await secs(4.0); var d := v.global_basis.y; d.y = 0; d = d.normalized(); if d.length() < 0.5: d = Vector3.RIGHT
		put(v.global_position - d * 8.0, atan2(-d.x, -d.z)); await secs(2.5); main.hud._left = 0.0; await play.call("rescue_play", 0.5); await look.call("rescue_wide", v.global_position, Vector3(7, 3.2, 6)); main.net.crew.hook(main.truck); await secs(0.5); await play.call("rescue_strap", 0.9); idle()
	if one.call("stuck"): await clean_.call(); var j := make("rescue", "stuck"); jobs.add(j); await secs(3.0); await look.call("stuck", jobs.victims[j.data.vic].global_position, Vector3(4.5, 2.0, 4.5))
	if one.call("cargo"):
		for q in [["ridgeback", "food"], ["ridgeback", "drums"], ["ridgeback", "pipes"], ["homesteader", "eggs"], ["xj", "canoe"], ["yj", "firewood"], ["oldmule", "generator"], ["oldmule", "canoe"], ["yj", "glass"]]:
			await clean_.call(); main.save.truck = q[0]; main.respawn_truck(true); var j := make("supply", q[1]); jobs.add(j); put(Jobs.vec(j.at), 0.6); await secs(1.5); jobs.press(); await secs(1.5); main.hud._left = 0.0; await look.call("cargo_%s_%s" % q, main.truck.global_position, Vector3(4.2, 2.6, 4.6), false, 0.5)
		main.save.truck = "ridgeback"; main.respawn_truck(true)
	if one.call("pickup"): await clean_.call(); var j := make("supply", "food"); jobs.add(j); jobs.track(j.id); put(Jobs.vec(j.at), 0.4); await secs(2.0); main.hud._left = 0.0; jobs.radio_left = 0.0; await play.call("pickup_play", 0.4); await look.call("pickup_wide", Jobs.vec(j.at), Vector3(-8, 4.0, 9)); jobs.press(); await secs(1.2); main.hud._left = 0.0; await play.call("loaded_play", 0.35)
	if one.call("parts"):
		await clean_.call(); var row := Node3D.new(); main.add_child(row); var i := 0
		for c in JobLibrary.CARGO.values(): var n := JobArt.cargo(c); row.add_child(n); var p := ground.on(52.0 + (i % 6) * 2.6, -112.0 + (i / 6) * 4.6); n.position = p; n.rotation.y = 0.5; i += 1
		await look.call("parts", ground.on(58.5, -109.5), Vector3(0, 6.0, 10.5), false, 0.0); row.queue_free()
	if one.call("flag"): await clean_.call(); var j := make("reach", "lakeview", Vector3.INF, 50, 1500); jobs.add(j); put(Jobs.vec(j.at) + Vector3(-1.5, 0, 0), 2.4); jobs.track(j.id); await secs(2.0); await play.call("flag_before", 0.6); jobs.press(); await secs(0.6); await play.call("flag_planted", 0.6); await look.call("flag_wide", Jobs.vec(j.at), Vector3(-9, 3.4, -8))
	if one.call("log"): await clean_.call(); var j := make("crew", "", Vector3.INF, 60, 900); jobs.add(j); var d: Vector3 = main.pt(j.data.trail, j.data.i + 2) - main.pt(j.data.trail, j.data.i); put(Jobs.vec(j.at) - d.normalized() * 9.0, atan2(-d.x, -d.z)); await secs(2.0); await play.call("log", 0.35)
	if one.call("scout"): await clean_.call(); main.hour = 16.6; var j := make("scout", "evening"); jobs.add(j); put(Jobs.vec(j.at), 0.0); await secs(1.5); await look.call("scout", Jobs.vec(j.at), Vector3(6, 2.4, 7)); await play.call("scout_play", 0.0)
	if one.call("trailer"):
		await clean_.call(); main.net.haul.buy_for_test(); var h: Haul = main.net.haul; var j := make("rescue", "tow"); jobs.add(j); var v: Victim = jobs.victims[j.data.vic]; await secs(2.0); put(v.global_position - v.global_basis.z * 15.0, v.global_rotation.y); await secs(0.2); h.mine.follow(main.truck); await secs(4.0); h.press(KEY_J); await secs(3.0); h.press(KEY_K); await secs(3.6); await look.call("trailer_up", v.global_position, Vector3(7, 3.0, 5)); await secs(4.0); h.press(KEY_J); await secs(2.0); await look.call("trailer_on", h.mine.global_position, Vector3(7, 3.4, 6))
		await clean_.call(); j = make("supply", "timber"); jobs.add(j); put(Jobs.vec(j.at), 0.5); await secs(1.0); h.mine.follow(main.truck); await secs(3.0); jobs.press(); await secs(1.5); await look.call("trailer_timber", h.mine.global_position, Vector3(6, 3.2, 5)); h.mine.unhitch(); h.bring_back()
	if one.call("post"): await clean_.call(); var s: Dictionary = jobs.stops.values()[5]; await look.call("post", s.at, Vector3(8, 3.5, 8))
	if one.call("screens"):
		await clean_.call(); main.save.jobs = {"rescue": 6, "supply": 11, "reach": 2, "trail": 5}; main.save.mastery = {"ridgeback": 17, "xj": 6}; main.save.owned = ["ridgeback", "xj"]; main.save.earned = 21450; main.save.trails = {"Timber Run": {"medal": 3, "time": 142.0, "by": {"ridgeback": 3, "xj": 1}}, "Lakeshore Loop": {"medal": 2, "time": 233.0, "by": {"ridgeback": 2}}, "Muddy Creek": {"medal": 1, "time": 260.0}}; main.save.found = ["Fire Lookout", "Fishing Dock", "Hunter's Camp"]; main.save.flags = ["campknoll", "easyknoll", "lakeview"]; main.save.crates = [1, 2, 3]
		jobs._rng.seed = 77; var from := ground.on(60, -118); put(from, -0.6)
		for k in 6: var j := jobs.fresh_one(jobs._rng, from if k < 4 else ground.on(500, 200)); if not j.is_empty(): jobs.add(j, false)
		await secs(1.5); main.hud._left = 0.0; var j2: Dictionary = jobs.open().filter(func(x): return x.type == "supply")[0]; jobs.track(j2.id); jobs._radio_at = -999.0; jobs.radio_left = 0.0; jobs._call(jobs.open().filter(func(x): return x.type == "rescue")[0]); jobs.radio_left = 5.0; await play.call("hud_radio", 0.0)
		main.menu.show_map(); await secs(0.2); await snap.call("map"); main.menu.back(); for p in 4: main.menu.log_page = p; main.menu.show_log(); await snap.call("log%d" % p)
		main.menu.show_help(); await snap.call("help"); main.menu.show_garage(); await snap.call("garage"); main.menu.show_pause(); await snap.call("pause"); main.menu.back()
	if one.call("night"): await clean_.call(); main.hour = 22.0; var j := make("rescue", "fuel"); jobs.add(j); await secs(2.0); main.truck.lights_on = true; put(jobs.victims[j.data.vic].global_position + Vector3(7, 0, 5), atan2(7, 5)); await secs(1.5); await play.call("night", 0.4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()

# ---------- two players: -- --jobs2=host and -- --jobs2=ADDRESS, at normal speed
func duo() -> void:
	jobs = main.jobs; var net: Net = main.net; var host_ := bot.arg("jobs2") == "host"; who = "Sam: " if host_ else "Ben: "; main.settings.name = "Sam" if host_ else "Ben"; begin(); main.new_game(); jobs.quiet = true; await bot.until(func(): return jobs.known(), 60.0); var t: Truck = main.truck
	var wait := func(s: float) -> void: await get_tree().create_timer(s).timeout
	var sync := func(n: int) -> void: idle(); net.rpc("_test_step", n); await bot.until(func(): return net.test_step >= n, 90.0); await wait.call(0.4)
	if host_: main.menu._host()
	else: main.menu._go(); net.join(bot.arg("jobs2"))
	await bot.until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 60.0); ok("connected", net.on); var other: int = 1 if not host_ else net.ghosts.keys()[0]
	# 1: the same list on both sides
	if host_:
		var j1 := make("rescue", "rolled"); jobs.add(j1); var j2 := make("supply", "food"); jobs.add(j2); jobs.add(make("reach", "campknoll", Vector3.INF, 50, 1400))
	await sync.call(1); ok("three objectives going on", await bot.until(func(): return jobs.open().size() == 3, 10.0)); print("LIST %s" % str(jobs.open().map(func(j): return [j.id, j.type, j.kind, j.at, snappedf(j.par, 0.001)])))
	var r: Dictionary = jobs.open()[0]; var v: Victim = jobs.victims[r.data.vic]; await wait.call(3.0); ok("the stranded truck lies on its side", v.global_basis.y.y < 0.45, "up %.2f at %s" % [v.global_basis.y.y, v.global_position.snapped(Vector3.ONE * 0.1)])
	# 2: Ben pulls it over, Sam stands by
	await sync.call(2); var m0 := int(main.save.money); var side := v.global_basis.y; side.y = 0.0; side = side.normalized() if side.length() > 0.3 else Vector3.RIGHT
	if host_: put(v.global_position + side.cross(Vector3.UP) * 14.0)
	else: put(v.global_position - side * 8.5, atan2(side.x, side.z)); await wait.call(2.0); ok("strap goes on", net.crew.hook(t) and t.hook == v.vic)
	if host_: await wait.call(2.0); ok("sees the friend's strap on it", await bot.until(func(): return net.ghosts[other].hook == v.vic, 6.0))
	var stop_ := Time.get_ticks_msec() + 45000
	while not r.done and Time.get_ticks_msec() < stop_:
		r = jobs.job(r.id) if not jobs.job(r.id).is_empty() else r
		if not host_: var back: bool = t.hook_from.z < 0.0; t.mode = 2; t.throttle = 0.0 if back else 0.7; t.brake = 0.7 if back else 0.0
		elif Time.get_ticks_msec() > stop_ - 1000: break
		await get_tree().process_frame
	idle(); net.crew.let_go(t); ok("back on its wheels, on both screens", await bot.until(func(): return v.global_basis.y.y > 0.8, 5.0), "up %.2f" % v.global_basis.y.y); await wait.call(1.5); var got := int(main.save.money) - m0
	ok("a rescue together pays both in full", got > 0 and int(main.save.jobs.get("rescue", 0)) == 1, "+$%d  who %s" % [got, r.who.size()]); await sync.call(3)
	if host_: for x in jobs.receipts: jobs._receipt.rpc(x)
	await wait.call(1.5); ok("the same news twice does not pay twice", int(main.save.money) - m0 == got)
	# 3: Ben loads up and loses the connection. Sam brings it in. Ben comes back and still gets paid.
	await sync.call(4); var s: Dictionary = jobs.open().filter(func(j): return j.type == "supply")[0]; var sid: int = s.id; m0 = int(main.save.money)
	if not host_:
		put(Jobs.vec(s.at)); await wait.call(1.5); jobs.press(); ok("loads the cargo", await bot.until(func(): return not jobs.job(sid).is_empty() and jobs.of(s).mine_(jobs.job(sid)) == 4, 5.0)); await wait.call(0.5); ok("and feels it", t.load_kg > 100.0)
	else: ok("sees the cargo on the friend's truck", await bot.until(func(): return jobs.of(s).held(jobs.job(sid), other) == 4, 12.0)); await wait.call(1.2); var bit: Node3D = jobs.props[sid].get_node("Bit0"); ok("right where the truck is", bit.global_position.distance_to(net.ghosts[other].global_position) < 3.0, "%.1f m" % bit.global_position.distance_to(net.ghosts[other].global_position))
	await sync.call(5)
	if not host_:
		await wait.call(1.0); net.leave(); await wait.call(1.0); ok("alone again, the list and the load stay", jobs.open().size() == 2 and jobs.of(s).mine_(jobs.job(sid)) == 4 and t.load_kg > 100.0); await wait.call(9.0); net.join(bot.arg("jobs2")); ok("comes back", await bot.until(func(): return net.on and net.ghosts.size() == 1, 25.0)); ok("and is paid for the run it helped with", await bot.until(func(): return int(main.save.money) > m0, 10.0), "+$%d" % (int(main.save.money) - m0)); ok("no ghost load left on the truck", t.load_kg == 0.0)
	else:
		ok("notices that Ben is gone, the load is on the ground", await bot.until(func(): return net.players.size() == 1 and jobs.of(s).loose(jobs.job(sid)).size() == 4, 25.0)); var b: Array = jobs.job(sid).data.bits[0]; put(Vector3(b[1], b[2], b[3])); await wait.call(1.5); jobs.press(); await wait.call(0.8); put(Jobs.vec(s.to)); await wait.call(1.5); jobs.press(); await wait.call(1.0); ok("Sam delivers it", jobs.job(sid).is_empty() or jobs.job(sid).done, "+$%d" % (int(main.save.money) - m0)); await bot.until(func(): return net.players.size() == 2, 60.0); other = net.players.keys().filter(func(x): return x != 1)[0]
	await wait.call(1.5); await sync.call(6)
	# 4: a trail. Ben drops out in the middle, comes back, and is not punished
	m0 = int(main.save.money); var hop := func(g: int) -> void: await bot.until(func(): return main.trail >= 0 and main.gate >= g, 40.0); var p: Vector3 = main.pt(1, main.gates[mini(main.gate, main.gates.size() - 1)]); t.place(p + Vector3.UP, 0.0); await wait.call(0.5)
	put(main.starts[1]); await wait.call(0.8)
	if host_: net.press(1); await wait.call(0.5)
	else: await bot.until(func(): return net.run.state == "gather", 20.0); net.press(-1)
	ok("on the trail together", await bot.until(func(): return main.trail == 1, 25.0)); var last: int = main.gates_of(1).size()
	for g in last:
		if not host_ and g == 2: net.leave(); await wait.call(2.0); net.join(bot.arg("jobs2")); ok("back on the trail by itself", await bot.until(func(): return net.on and main.trail == 1, 25.0), "gate %d" % main.gate); await wait.call(1.0); g = main.gate
		if main.gate > g: continue
		await hop.call(g); await bot.until(func(): return main.trail < 0 or main.gate > g, 60.0)
		if main.trail < 0: break
	ok("finished, paid in full", await bot.until(func(): return int(main.save.money) > m0, 20.0) and main.save.trails.has("Timber Run"), "+$%d  got %s of %d" % [int(main.save.money) - m0, net.run.got.values(), last]); print("PAID %s trail %d" % [who, int(main.save.money) - m0]); await sync.call(7)
	# 5: joining late pays for the part you were there for
	m0 = int(main.save.money); await wait.call(1.0)
	if host_: put(main.starts[1]); await wait.call(0.8); net.press(1); await wait.call(0.5); net.press(1); await bot.until(func(): return main.trail == 1, 15.0)
	var from := last - 2
	if host_:
		for g in from: await hop.call(g); await bot.until(func(): return main.gate > g, 20.0)
	else: await bot.until(func(): return net.run.state == "go" and net.run.gate >= from, 90.0); put(main.starts[1]); await wait.call(0.8); net.press(1); await bot.until(func(): return main.trail == 1, 15.0)
	if host_: await bot.until(func(): return net.run.who.size() == 2, 30.0)
	for g in range(from, last): await hop.call(g); await bot.until(func(): return main.trail < 0 or main.gate > g, 60.0)
	await bot.until(func(): return int(main.save.money) > m0, 15.0); var part := int(main.save.money) - m0; ok("late joiner is paid for a share" if not host_ else "the one who did it all gets it all", part > 0 and (part <= 100 if not host_ else part >= 100), "+$%d for %d of %d checkpoints" % [part, 2 if not host_ else last, last]); await sync.call(8)
	# 6: the host stops. Ben keeps what was going on.
	var left_ := jobs.open().size(); if host_: await wait.call(1.0); net.leave(); ok("host carries on alone", jobs.open().size() == left_)
	else: ok("the list stays when the host leaves", await bot.until(func(): return not net.on, 25.0) and jobs.open().size() == left_ and left_ >= 1, "%d" % left_); ok("and works on its own", jobs.is_host())
	await wait.call(1.0); DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()
