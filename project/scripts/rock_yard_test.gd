class_name RockYardTest
extends SideTest
## The proving ground. --yard=build writes maps/rock_yard. --yard=test checks it. --yard=drive lets a careful driver try every row (--rows=1,2 --rigs=yj,ridgeback --stock). --yard=FOLDER takes pictures.
var R := RandomNumberGenerator.new()
var P: Dictionary
func run(what: String) -> void:
	await wait(5); main.menu._go(); bot.active = true; main.settings.fuel = false; main.jobs.quiet = true; main.jobs.board.clear()
	if what == "build": await build()
	elif what == "drive": await drive()
	elif what == "test": await check()
	elif what == "moved": await moved(); return
	elif what == "host" or "." in what: await duo(what)
	elif what == "probe": await probe()
	elif bot.arg("strip") != "": await strip(what)
	else: await pictures(what)
	get_tree().quit()
func y_at(x: float, z: float) -> float: return main.world.height(x, z)
## Puts something at a height over the row's own flat ground, wherever the hole goes.
func put(k: int, u: float, d: float, up: float, o: Dictionary, b := Basis.IDENTITY) -> void:
	var p := RockYard.spot(k, u, d); var q := (Basis(Vector3.UP, RockYard.yaw_of(k)) * b).get_rotation_quaternion(); o.at = [snappedf(p.x, 0.001), snappedf(flat + up - main.packs.top(p.x, p.y), 0.001), snappedf(p.y, 0.001)]; o.q = [q.x, q.y, q.z, q.w]; P.things.append(o)
var flat := 0.0
const BOX := {"boulder_a": [-0.82, 0.79], "boulder_b": [-0.749, 0.722], "boulder_c": [-0.95, 0.735], "egg": [-0.72, 0.66], "block_a": [-0.7, 0.703], "block_b": [-0.85, 0.853], "table": [-0.4, 0.407]}
## A boulder whose top is `high` over what it lies on, a third of it in the ground.
func rock(k: int, u: float, d: float, base: float, high: float, wide: float, kinds := ["boulder_a", "boulder_b", "boulder_c", "block_a", "block_b", "egg"], tilt := 0.0) -> void:
	var t: String = kinds[R.randi() % kinds.size()]; var sy: float = high * 1.5 / (BOX[t][1] - BOX[t][0]); put(k, u, d, base + high - BOX[t][1] * sy, {"k": "rock", "t": t, "s": [snappedf(wide * R.randf_range(0.9, 1.1), 0.001), snappedf(sy, 0.001), snappedf(wide * R.randf_range(0.9, 1.1), 0.001)]}, Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, R.randf() * TAU))
func timber(k: int, u: float, d: float, up: float, rad: float, long: float, turn := 0.0, look := "old") -> void:      # lies across the row, its middle at `up`
	put(k, u, d, up, {"k": "log", "t": look, "s": [snappedf(rad, 0.001), long], "root": false, "seed": float(R.randi() % 9999), "x": {"bend": 0.02, "taper": 0.95, "moss": 0.4, "stubs": 0.0, "ends": ["cut", "cut"]}}, Basis(Vector3.UP, PI * 0.5 + turn))
func tire(k: int, type: String, u: float, d: float, up: float, standing: bool, loose := false, wild := 0.12) -> void:
	put(k, u, d, up, {"k": "loose" if loose else "tire", "t": type}, Basis(Vector3.UP, R.randf_range(-wild, wild)) * (Basis(Vector3.BACK, R.randf_range(-wild, wild) * 0.6) if standing else Basis(Vector3.BACK, PI * 0.5 + R.randf_range(-wild, wild) * 0.5)))
const PIT := {17: [0.6, 0.3, "puddle"], 18: [0.95, 0.4, "puddle"], 19: [1.7, 0.55, "puddle_thick"], 22: [0.1, 0.45, "mud"], 23: [0.75, 0.6, "mud"], 28: [0.15, 0.3, "mud"], 29: [0.25, 0.62, "mud"], 30: [0.3, 0.64, "sticky_hard"], 31: [0.95, 0.64, "puddle_thick"]}      # dug out, and mud or water on top of that
func build() -> void:
	R.seed = 24; var W: World = main.world; var c := RockYard.MID; P = MapPacks.fresh("Proving ground"); P.id = RockYard.PACK; P.author = "Hollow Ridge"; P.about = "34 rows, 40 to 100 feet long: rocks, ramps, tires, logs and mud, from easy to impossible. It lies on a map of its own."
	flat = World.LEVEL
	var set_ := func(into: Dictionary, x: int, z: int, v: int) -> void:
		if v == 0: return
		var k := Vector2i(x / 16, z / 16); var a: PackedInt32Array = into.get(k, PackedInt32Array())
		if a.is_empty(): a.resize(256)
		a[(z % 16) * 16 + x % 16] = v; into[k] = a
	for z in range(445, 546):
		for x in range(464, 572):
			var wx := x * 2.0 - World.HALF; var wz := z * 2.0 - World.HALF; var down := 0.0; var i := z * World.N + x
			for k in PIT:
				var q := RockYard.in_row(k, Vector3(wx, 0, wz))
				if absf(q.x) < 4.0 and q.y > 1.0 and q.y < RockYard.PIT_LONG + 0.8:
					down = PIT[k][0]; if k == 31: down += [0.0, 0.3, 0.0, -0.25][int(q.y * 0.5) % 4]      # an uneven floor, so it drops away under you
					set_.call(P.mud, x, z, roundi(PIT[k][1] / W.mud.full * 255.0))
					if PIT[k][2] != "mud": P.mud_kinds[Vector2i(x, z)] = Mud.NAMES.find(PIT[k][2])
			if down != 0.0: set_.call(P.ground, x, z, roundi(-down * 100.0))
	print("GROUND ", MapPacks.write(P, "res://maps"), ""); main.packs.play(); await wait(20)
	for k in 2:      # boulders, close together, and big ones at the sides so nobody slips past
		var high: float = RockYard.ROWS[k][2]; var gap := 0.62 + high * 0.95; var d := gap * 0.5; var j := 0
		while d < RockYard.long_of(k):
			var u := -2.5 + (gap * 0.5 if j % 2 else 0.0)
			while u < 2.6: rock(k, u + R.randf_range(-0.12, 0.12), d + R.randf_range(-0.14, 0.14), 0.0, high * R.randf_range(0.62, 1.0), gap * R.randf_range(0.42, 0.56)); u += gap
			d += gap * 0.88; j += 1
	for k in range(2, 9):      # jagged: rows of blocks side by side, tall and low by turns, with a hole behind each row for a wheel to drop into. On the climbs they stick out of the slope
		var flat_: bool = RockYard.ROWS[k][1] == "blocks"; var high: float = RockYard.ROWS[k][2 if flat_ else 4]; var a := 0.0 if flat_ else deg_to_rad(RockYard.ROWS[k][2]); var step := (1.25 + high * 0.38) * cos(a); var j := 0; var d := 0.8 * cos(a) + (0.0 if flat_ else 0.7)
		while d < RockYard.LONG * cos(a) - 0.3 + (0.0 if flat_ else 0.5):
			for i in 5:
				var u := -2.3 + i * 1.15 + (0.3 if j % 2 else -0.2); var tall: bool = (i + j) % 2 == 0; var up := high * (R.randf_range(1.0, 1.14) if tall else R.randf_range(0.5, 0.66)); rock(k, u + R.randf_range(-0.06, 0.06), d + R.randf_range(-0.1, 0.1), RockYard.level_at(k, d), up / maxf(cos(a), 0.6) if not flat_ else up, R.randf_range(0.6, 0.7), ["block_a", "block_b", "boulder_c"], a * 0.6)
			d += step; j += 1
	for k in 5: for q in 10: for s in [-1.0, 1.0]: rock(k, s * 3.35, 0.6 + q * 1.3, 0.0, maxf(float(RockYard.ROWS[k][2]) * 1.15, 0.7), 0.7)
	for q in 16: rock(26, [-0.5, 0.45][q % 2] + R.randf_range(-0.15, 0.15), 1.4 + q * 0.7, 0.05, R.randf_range(0.6, 1.0) * float(RockYard.ROWS[26][2]), R.randf_range(0.42, 0.6))
	for j in 14: for i in 5: rock(27, -2.2 + i * 1.1 + R.randf_range(-0.25, 0.25), 0.5 + j * 0.85 + R.randf_range(-0.15, 0.15), RockYard.level_at(27, 0.5 + j * 0.85), R.randf_range(0.5, 0.8) if (i + j) % 2 else R.randf_range(0.2, 0.35), R.randf_range(0.42, 0.58), ["block_a", "block_b", "boulder_c", "boulder_a"])
	for j in 11: for i in 7: tire(14, "car", -2.4 + i * 0.8 + (0.4 if j % 2 else 0.0), 0.5 + j * 1.05, 0.2 - 0.36, true)      # only the tops look out
	for j in 14: for i in 6: tire(15, ["car", "mudder"][R.randi() % 2], -2.45 + i * 0.95 + (0.4 if j % 2 else 0.0) + R.randf_range(-0.15, 0.15), 0.5 + j * 0.86, R.randf_range(0.1, 0.16), false)
	for j in 8: for i in 6: tire(16, "tractor", -2.5 + i * 0.95 + (0.45 if j % 2 else 0.0), 0.8 + j * 1.55, R.randf_range(0.6, 0.74) - 0.74, true)
	var heap := func(k: int, many: int, types: Array, bed: float) -> void:
		var done := []
		for _t in 3000:
			if done.size() >= many: break
			var type: String = types[R.randi() % types.size()]; var T: Dictionary = MapPacks.types().tires[type]; var u := R.randf_range(-3.0, 3.0); var d := R.randf_range(1.8, RockYard.PIT_LONG); var over := done.filter(func(e): return Vector2(u - e.x, d - e.y).length() < (e.z + T.radius) * 0.8).size()
			if over > 2: continue
			tire(k, type, u, d, bed + 0.1 + over * 0.5 + T.width * 0.5, false, true, 0.25); done.append(Vector3(u, d, T.radius))
	var under := func(k: int, type: String, bed: float) -> void:      # held ones below, so loose ones have something to roll about on
		var T: Dictionary = MapPacks.types().tires[type]; var gap: float = T.radius * 2.25; var j := 0; var d := 2.0
		while d < RockYard.PIT_LONG:
			var u := -2.9 + (gap * 0.5 if j % 2 else 0.0)
			while u < 3.1:
				var up := R.randf() < 0.4; tire(k, type, u + R.randf_range(-0.12, 0.12), d + R.randf_range(-0.12, 0.12), (-T.radius + R.randf_range(0.1, 0.35) if up else bed + T.width * R.randf_range(0.5, 0.9)), up, false, 0.35); u += gap      # half of them on edge, looking out of the mud
			d += gap * 0.95; j += 1
	under.call(17, "mudder", -0.9); under.call(18, "tractor", -1.35); heap.call(17, 24, ["car", "mudder", "mudder"], -0.65); heap.call(18, 28, ["mudder", "tractor", "tractor"], -1.0); heap.call(19, 22, ["tractor", "loader"], -1.7)
	for j in 9: for i in 5: tire(19, "loader", -2.9 + i * 1.4 + (0.5 if j % 2 else 0.0), 2.2 + j * 1.85, -2.25 + 0.92 - 0.05 + (0.6 if (i * 2 + j) % 5 == 0 else 0.0), true)      # one in five looks out
	for j in 11: timber(20, 0, 0.5 + j * 1.05, 0.13 - 0.11, 0.11, 5.6, R.randf_range(-0.06, 0.06), "pine")
	for j in 9: timber(21, 0, 0.7 + j * 1.25, 0.12, 0.2 + 0.02 * (j % 3), 6.4, (0.5 if j % 2 else -0.5) + R.randf_range(-0.08, 0.08), ["old", "dead", "pine"][j % 3])
	for j in 13: timber(22, 0, 1.3 + j * 1.35, -0.55 + 0.3 + R.randf_range(-0.04, 0.05), 0.24, 8.0, R.randf_range(-0.14, 0.14), "dead")
	for j in 10: timber(23, 0, 1.5 + j * 1.75, -1.35 + 0.55 + R.randf_range(-0.05, 0.1), 0.34, 7.6, R.randf_range(-0.18, 0.18), "old")
	for q in [22, 23]: for d in [0.0, RockYard.PIT_LONG + 1.9]: timber(q, 0, d, 0.0, 0.17, 8.4, 0.0, "pine")
	for j in 10: var many: int = [1, 3, 4, 3, 1][j % 5]; for i in many: timber(24, 0, 0.7 + j * 1.18, 0.12 + i * 0.36, 0.21, 5.6, R.randf_range(-0.05, 0.05), ["old", "dead", "pine"][(i + j) % 3])
	for i in 5: timber(25, 0, 2.6 + (i % 2) * 0.12, 0.16 + i * 0.36, 0.21, 5.8, R.randf_range(-0.03, 0.03), "old")      # a wall taller than the hood, and heavy logs behind it
	for i in 4: timber(25, 0, 4.4 + (i % 2) * 0.1, 0.16 + i * 0.36, 0.21, 5.8, R.randf_range(-0.03, 0.03), "dead")
	for d in [1.2, 5.4, 6.1]: put(25, 0.0, d, 0.3, {"k": "loose", "t": "heavy"}, Basis(Vector3.UP, PI * 0.5 + R.randf_range(-0.25, 0.25)))
	var count := {}; for o in P.things: count[o.k] = count.get(o.k, 0) + 1
	print("YARD ", MapPacks.write(P, "res://maps"), " ", count)
func check() -> void:
	for q in [RockYard.SCORES, "user://" + RockYard.FIRST[1]]: DirAccess.remove_absolute(q)
	for q in [[RockYard.FIRST[0], '{"26|xj|built": {"tries": 6, "made": 1, "best": 23.0, "winch": false, "far": 1.0, "lean": 70.0}, "5|xj|built": {"tries": 1, "made": 1, "best": 9.0}}'], ["user://" + RockYard.SHEET, "the old sheet"]]: var w := FileAccess.open(q[0], FileAccess.WRITE); w.store_string(q[1]); w.close()
	var before: String = JSON.stringify(main.save); await wait(120); var Y := RockYard.open; ok("it opens", main.world.flat and Y != null and main.packs.awake); if Y == null: return
	Y._scores_in()
	ok("the old results are kept, and the log wall's go on", FileAccess.get_file_as_string("user://" + RockYard.FIRST[1]) == "the old sheet" and Y.scores.keys() == ["26|xj|built"] and FileAccess.file_exists(RockYard.FIRST[0]), str(Y.scores.keys()))
	ok("with a fully built K10", main.truck.id == "ridgeback" and TruckLibrary.UPGRADES.keys().all(func(u): return main.truck.level(u) == TruckLibrary.UPGRADES[u]) and main.truck.global_basis.y.y > 0.98)
	var bad := []; for k in RockYard.ROWS.size(): Y.to_row(k); await wait(50); var q := RockYard.in_row(k, main.truck.global_position); if absf(q.x) > 0.6 or absf(q.y + 4.6) > 1.0 or main.truck.global_basis.y.y < 0.97: bad.append([k + 1, q, main.truck.global_basis.y.y])
	ok("the truck stands straight before every row", bad.is_empty(), str(bad)); Y.scores.clear(); Y.to_row(0); Y.drive("yj", false); ok("another truck in the same row", main.truck.id == "yj" and Y.near(main.truck.global_position) == 0 and main.truck.level("tires") == 0)
	main._key(KEY_4); ok("4: built", main.truck.level("tires") == 3 and Y.built); main._key(KEY_2); ok("2: Cherokee", main.truck.id == "xj"); await wait(60); var r := await go(0, 60.0); ok("driving a row counts", r and Y.scores.has("1|xj|built") and Y.scores["1|xj|built"].made == 1, str(Y.scores)); main._key(KEY_R); await wait(30); ok("R goes back to its start", absf(RockYard.in_row(0, main.truck.global_position).y + 4.6) < 1.0)
	for q in [32, 33]: await go(q, 60.0); var got: Dictionary = Y.scores.get("%d|xj|built" % (q + 1), {}); ok("row %d says at how many degrees" % (q + 1), got.get("deg", 0.0) > 40.0 and got.get("deg", 0.0) < 74.0 and got.get("how", "") != "", str(got))
	Y.go_to(17); ok("going to a row from the page", Y.near(main.truck.global_position) == 17)
	ok("the sheet says it", "YES" in Y.sheet() and "Boulders, 1 foot" in Y.sheet()); var f := FileAccess.get_file_as_string("user://" + RockYard.SHEET); ok("and it is a file", "Cherokee" in f and "YES" in f); print(Y.sheet()); var m: Menu = main.menu; m.show_dev(); ok("the dev tools have the trucks", m.page == "dev"); m.shut()
	var was_: Dictionary = JSON.parse_string(before); ok("money and trucks as they were", was_.money == main.save.money and not FileAccess.file_exists(main.path(main.slot)), str(main.save.money)); print("YARD DONE")
## The careful driver goes straight through a row, and backs up for another run when it hangs.
func go(k: int, most: float, note := {}) -> bool:
	var Y := RockYard.open; var t: Truck = main.truck; Y.to_row(k); await wait(70); t.mode = 2; var had: int = Y.scores.get(Y.key_of(k, t.id, Y.built), {}).get("made", 0); var clock := 0.0; var stuck := 0.0; var push := 0.0; var retreat := 0.0; var best := -9.0; var pitch := 0.0; var kind: String = RockYard.ROWS[k][1]
	while clock < most:
		var q := RockYard.in_row(k, t.global_position); var dt := 1.0 / 120.0; clock += dt; pitch = maxf(pitch, rad_to_deg(asin(clampf(-t.global_basis.z.y, -1, 1))))
		if Y.scores.get(Y.key_of(k, t.id, Y.built), {}).get("made", 0) > had: idle(); note.time = clock; note.pitch = pitch; return true
		if t.global_basis.y.y < 0.15 and not RockYard.measured(k): break
		var aim := RockYard.spot(k, 0.0, q.y + 5.0); var loc := t.global_transform.affine_inverse() * Vector3(aim.x, t.global_position.y, aim.y); t.crawl = 0.0
		if retreat > 0.0: retreat -= dt; t.throttle = 0.0; t.brake = 0.7; t.steer_in = 0.0
		else:
			t.brake = 0.0; t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1); t.crawl = (1.5 if not kind in ["ramp", "climb", "steep"] else 2.2) + push; t.throttle = 0.6; stuck += dt
			if q.y > best + 0.25: best = q.y; stuck = 0.0
			if bot.arg("dbg") != "" and int(clock * 120.0) % 30 == 0: print("  t %.1f d %.2f nose %.0f v %.2f crawl %.1f gas %.2f slip %s load %s len %s cg %.2f spin %s rev %s mode %d kind %s mu %s grnd %s" % [clock, q.y, rad_to_deg(asin(-t.global_basis.z.y)), t.speed(), t.crawl, t.crawl_gas, t.wheels.map(func(w): return snappedf(w.slip, 0.1)), t.wheels.map(func(w): return roundi(w.load)), t.wheels.map(func(w): return snappedf(w.length, 0.01)), t.center_of_mass.y, t.wheels.map(func(w): return snappedf(w.spin * t.radius, 0.1)), t.reverse, t.mode, t.wheels.map(func(w): return w.kind), t.wheels.map(func(w): return snappedf(w.mu, 0.01)), t.wheels.map(func(w): return w.grounded)])
			if stuck > 3.5: retreat = 1.6; stuck = 0.0; push = minf(push + 0.7, 2.6); best = q.y - 2.0
		await get_tree().physics_frame
	idle(); t.crawl = 0.0; note.time = clock; note.pitch = pitch
	if Y.row >= 0: Y._end(false)
	note.far = Y.scores.get(Y.key_of(k, t.id, Y.built), {}).get("far", 0.0); return false
func drive() -> void:
	await wait(60); var Y := RockYard.open; Y.scores.clear(); var rows := range(RockYard.ROWS.size()) if bot.arg("rows") == "" else Array(bot.arg("rows").split(",")).map(func(v): return int(v) - 1); var rigs := ["ridgeback", "xj", "yj"] if bot.arg("rigs") == "" else Array(bot.arg("rigs").split(","))
	for id in rigs:
		for k in rows:
			Y.drive(id, bot.arg("stock") == ""); await wait(10); var n := {}; var made := await go(k, 75.0, n); print("ROW %2d %-24s %-9s %s %4.0f s  %3d%%  nose up %d" % [k + 1, RockYard.ROWS[k][0], RockYard.name_of(id), "YES" if made else "no ", n.time, 100 if made else roundi(n.get("far", 0.0) * 100.0), roundi(n.pitch)] + ("   " + Y.short(k, id, Y.built) if RockYard.measured(k) else ""))
	print("DRIVE DONE")
func pictures(dir: String) -> void:
	main.hour = 10.0; main.hud.visible = false; main.set_process(false); await wait(120); var c: Camera3D = main.cam; var see := func(nm: String, a: Vector3, b: Vector3, fov := 60.0) -> void:
		c.fov = fov; c.global_position = a; c.look_at(b); for q in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.save_jpg(dir + "/" + nm + ".jpg", 0.9)
	var g := y_at(21, -64); await see.call("a_all", Vector3(-52, g + 34, 34), Vector3(24, g, -44), 70.0); await see.call("b_all", Vector3(94, g + 34, -100), Vector3(18, g, -36), 70.0); await see.call("c_middle", Vector3(-30, g + 2.4, -52.5), Vector3(20, g + 1.0, -56), 70.0)
	for k in ([] if bot.arg("rows") == "0" else range(RockYard.ROWS.size()) if bot.arg("rows") == "" else Array(bot.arg("rows").split(",")).map(func(v): return int(v) - 1)):
		RockYard.open.drive(["ridgeback", "xj", "yj"][k % 3], true); RockYard.open.to_row(k); await wait(50); var a := RockYard.spot(k, -4.6, -7.0); var b := RockYard.spot(k, 0.0, RockYard.long_of(k) * 0.4); await see.call("row_%02d" % (k + 1), Vector3(a.x, g + 3.6, a.y), Vector3(b.x, g + 0.6, b.y), 62.0)
	if bot.arg("rows") != "0": for q in [[32, 24.0, 5.0], [33, 24.0, 3.0]]: RockYard.open.to_row(q[0]); var a := RockYard.spot(q[0], 13.0 if q[0] == 32 else -15.0, -14.0); var b := RockYard.spot(q[0], 0.0, 12.0); await see.call("long_%d" % (q[0] + 1), Vector3(a.x, g + 7.0, a.y), Vector3(b.x, g + q[2], b.y), 75.0)
	main.hud.visible = true; main.menu.show_dev(); await see.call("page", Vector3(-20, g + 6.0, -52), Vector3(20, g, -56), 70.0)
	print("PICTURES DONE")
## How high it really is, every 30 cm along both wheel tracks, in centimetres.
func probe() -> void:
	await wait(60); var sp: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for k in RockYard.ROWS.size():
		for u in [-0.85, 0.85]:
			var line := ""; var g := y_at(RockYard.lane_x(k), RockYard.spot(k, 0, -2).y)
			for i in roundi(RockYard.long_of(k) / 0.3) + 6: var p := RockYard.spot(k, u, i * 0.3 - 0.3); var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, g + 9.0, p.y), Vector3(p.x, g - 4.0, p.y), 1); var h := sp.intersect_ray(q); line += "%4d" % (roundi((h.position.y - g) * 100.0) if h else -999)
			print("%2d %5.2f %s" % [k + 1, u, line])
## Pictures of a truck on its way through one row: --yard=FOLDER --strip=5 --rigs=ridgeback
func strip(dir: String) -> void:
	main.hour = 10.0; main.hud.visible = false; await wait(60); process_priority = 1000
	for r in bot.arg("strip").split(","):
		var k := int(r) - 1; RockYard.open.drive(bot.arg("rigs") if bot.arg("rigs") != "" else "ridgeback", true); _eye = k; go(k, 13.0); await wait(260)
		for n in 6: await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.save_jpg("%s/strip_%02d_%d.jpg" % [dir, k + 1, n], 0.9); await wait(130)
		await wait(300)
	print("PICTURES DONE")
var _eye := -1
func _process(_dt: float) -> void:
	if _eye < 0: return
	var t: Vector3 = main.truck.global_position; var c: Camera3D = main.cam; var q := RockYard.in_row(_eye, t); var a := RockYard.spot(_eye, -5.6, q.y + 1.4); c.global_position = Vector3(a.x, t.y + 0.9, a.y); c.look_at(t - Vector3.UP * 0.3); c.fov = 62.0
## From the normal map to it and back, as from the title screen: --yard=moved
static var _step := 0
func moved() -> void:
	_step += 1; await wait(40)
	if _step == 1:
		main.save.money = 4321; main.save.truck = "homesteader" if Truck.TRUCKS.has("homesteader") else main.save.truck; bot.active = false; main.store(); ok("a save on the normal map", main.used(main.slot) and not main.world.flat and not RockYard.PACK in MapPacks.on()); main.menu.show_title(); main.play(); ok("off to it", RockYard.start(main) == "")
	elif _step == 2:
		ok("on it", main.world.flat and main.map_id == "proving_ground" and RockYard.open != null and main.truck.id == "ridgeback" and main.truck.level("tires") == 3); main.save.money = 5; bot.active = false; main.store(); await go(0, 60.0); main.menu.show_title(); main.menu._go(); ok("and home again", RockYard.open.leave() == "")
	else:
		ok("back on the normal map with everything as it was", not main.world.flat and RockYard.open == null and int(main.save.money) == 4321 and main.world.data.trails.size() > 3 and MapPacks.on().is_empty(), str(main.save.money)); print("YARD DONE"); get_tree().quit()
## Two players in it: --yard=host --port=N and --yard=127.0.0.1 --port=N
func duo(how: String) -> void:
	var host := how == "host"; var net: Net = main.net; main.settings.name = "Sam" if host else "Ben"; var tell := func(nm: String, good: bool, note := "") -> void: ok(("Host: " if host else "Ben: ") + nm, good, note)
	var until := func(f: Callable, s: float) -> bool: return await bot.until(f, s)
	if host: RockYard.open.drive("ridgeback", true); RockYard.open.to_row(2); await wait(60); tell.call("hosts from the proving ground", net.host())
	elif not main.world.flat:      # --from=normal: the host's map takes us along
		for q in 30: net.join(how); await until.call(func(): return net.on or net.joining <= 0.0, 20.0)
		return
	else:
		if bot.arg("from") == "": RockYard.open.drive("yj", true); RockYard.open.to_row(3); await wait(30); net.join(how)
		await until.call(func(): return net.on, 90.0); RockYard.open.drive("yj", true); RockYard.open.to_row(3)
	tell.call("together", await until.call(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 200.0), net.note)
	if not net.on: return
	var g: Truck = net.ghosts.values()[0]; tell.call("sees the other's built truck", await until.call(func(): return g.id == ("yj" if host else "ridgeback") and g.level("tires") == 3, 20.0), "%s %d" % [g.id, g.level("tires")])
	var Y := RockYard.open; if host: Y.drive("ridgeback", true); Y.to_row(1)
	else: Y.to_row(3 if false else 2)
	Y.scores.clear(); var k := 1 if host else 2; var r := await go(k, 75.0); tell.call("drives a row while the other drives his", r and Y.scores.size() == 1, str(Y.scores)); await bot.until(func(): return false, 3.0); tell.call("no leaving while together", Y.leave() != "" and RockYard.open != null)
	if not host: var at := RockYard.in_row(1, g.global_position); tell.call("sees him behind his row", at.y > 7.0, str(at)); await bot.until(func(): return false, 2.0)
	else: await bot.until(func(): return not net.ghosts.values().any(func(q): return q.visible) or net.ghosts.is_empty(), 60.0)
	net.leave(); await wait(20); print("YARD DUO DONE")
