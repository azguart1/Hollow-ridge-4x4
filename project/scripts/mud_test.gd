class_name MudTest
extends WetTest
## Checks and numbers for the four kinds of wet places. test_driver.gd starts it: -- --mudkinds   (=drive only the table, =free only getting out, =rules the quick ones)
const PIT := 16.0               # metres long, like the pits in the test yard
const DEEP := {"mud": 0.42, "sticky": 0.55, "sticky_hard": 0.64, "puddle": 0.5, "puddle_thick": 0.6, "muddy_water": 0.3}      # how deep the pits are there
const BUILT := {"tires": 3, "lift": 2, "engine": 2, "lockers": 1, "winch": 1}

## The lane from wet_test.gd with one pit in it, `deep` metres, firm ground before and after.
func pit(kind: String, deep := -1.0) -> void:
	if deep < 0.0: deep = DEEP[kind]
	var m: Mud = main.world.mud; var L: MapLayer = main.packs; m.smooth_out()
	if not L.awake: L.wake(); L.set_bare([[LANE[0], LANE[1], 40.0]])
	var c := L.top(LANE[0], LANE[1]); var r := Rect2i(int((0.0 + World.HALF) / 2.0), int((-66.0 + World.HALF) / 2.0), 31, 11)
	for q in r.size.x * r.size.y:
		var x := r.position.x + q % r.size.x; var z := r.position.y + q / r.size.x; var i: int = z * World.N + x; var own: float = L.h0[i] + L.b0[i * m.step + 1] / 255.0 * m.full; L.dq[i] = roundi((c - own) * 100.0)
		var far := maxf(absf(x * 2.0 - World.HALF - LANE[0]) - PIT * 0.5 + 1.0, absf(z * 2.0 - World.HALF - LANE[1]) - 4.0); L.dm[i] = roundi(deep / m.full * 255.0 * (1.0 - smoothstep(-0.2, 1.8, far))) - L.b0[i * m.step + 1]
	L.touch(r); L.reshape(r); L.wet_ground(r); L.finish(); m.set_places(m.spread([{"kind": kind, "at": [LANE[0] - PIT * 0.5, LANE[1]], "to": [LANE[0] + PIT * 0.5, LANE[1]], "r": 7.0}])); await ticks(3)
func hands(go: float) -> void:      # a driver who keeps to the middle and wants this speed. Below 0: full gas
	var t: Truck = main.truck; t.throttle = 1.0 if go < 0.0 else clampf((go - t.speed()) * 0.6 + 0.2, 0.0, 1.0); t.steer_in = clampf((t.global_position.z - LANE[1]) * 0.25 + atan2(-t.global_basis.z.z, -t.global_basis.z.x) * 1.5, -1, 1)
func start(id: String, up: Dictionary, mode: int, x: float) -> void:
	fit(up, id); var t: Truck = main.truck; t.mode = mode; t.locked = t.level("lockers") > 0; var h: float = main.world.height(x, LANE[1]); t.place(Vector3(x, h + main.world.mud.thick(x, LANE[1]) + 0.8, LANE[1]), -PI / 2.0); await secs(1.5)
const HALF_WAY := PIT * 0.5
## Through the pit with a run-up. {through, far: metres into it, time, slowest, out: speed at the far side, sink, water, clog, jolt}
func cross(go: float, run_up: float, limit := 25.0) -> Dictionary:
	var t: Truck = main.truck; var r := {"through": false, "far": 0.0, "time": 0.0, "slowest": 99.0, "out": 0.0, "sink": 0.0, "axle": 0.0, "clog": 0.0, "hung": 0.0, "jolt": 0.0}; var still := 0.0; var was := t.linear_velocity; var x0: float = LANE[0] - HALF_WAY
	while r.time < limit:
		hands(run_up if t.global_position.x < x0 - 1.0 else go); await get_tree().physics_frame; var x := t.global_position.x - x0; r.jolt = maxf(r.jolt, (t.linear_velocity - was).length() * 120.0 / 9.81); was = t.linear_velocity
		if x < 0.0: r.time = minf(r.time + 1.0 / 240.0, limit); if r.time > limit * 0.5: break
		if x < 0.0: continue
		if r.far == 0.0: r.time = 0.0
		r.time += 1.0 / 120.0; r.far = maxf(r.far, x); r.sink = maxf(r.sink, sink()); r.hung = maxf(r.hung, t.hung); r.slowest = minf(r.slowest, t.speed())
		for w in t.wheels: r.clog = maxf(r.clog, w.clog); r.axle = maxf(r.axle, maxf(w.sink, w.water))
		if x > PIT + 2.0: r.through = true; r.out = t.speed(); break
		still = still + 1.0 / 120.0 if absf(t.speed()) < 0.15 else 0.0
		if still > 4.0: break
	idle(); return r
## Rock it like a person: back until it stops, forward until it stops. How many times until it is out at either end, or 0 when it never gets out.
func rock(most := 14, gas := 0.55) -> Array:
	var t: Truck = main.truck; var time := 0.0
	for n in most:
		for way in [-1, 1]:
			t.throttle = 0.0; t.brake = 0.0; var still := 0.0; var k := 0.0; var s0 := t.global_position.x
			while k < 6.0 or k < 25.0 and absf(t.speed()) > 0.3:      # nobody turns round while it still goes
				if way < 0: t.brake = gas; t.throttle = 0.0
				else: t.throttle = gas; t.brake = 0.0
				t.steer_in = 0.0; await get_tree().physics_frame; k += 1.0 / 120.0; time += 1.0 / 120.0; still = still + 1.0 / 120.0 if absf(t.speed()) < 0.12 else 0.0
				if absf(t.global_position.x - LANE[0]) > HALF_WAY + 1.0: idle(); return [n + 1, time]
				if k > 1.2 and still > 0.4: break
			if bot.arg("tell") != "": print("ROCK %d %d moved %.2f, %.1f s, sink %.2f" % [n, way, t.global_position.x - s0, k, sink()])
	idle(); return [0, time]
func dig_in(secs_ := 5.0) -> float:
	var t: Truck = main.truck; var time := 0.0
	while time < secs_: t.throttle = 1.0; await get_tree().physics_frame; time += 1.0 / 120.0; if absf(t.global_position.x - LANE[0]) > 3.0: break
	idle(); await secs(1.0); return sink()
func one(r: Dictionary) -> String: return "%s %4.1f m in %4.1f s, slowest %.1f, out %.1f m/s, sank %.2f (hub at 0.47) wheel %.2f under, clog %.1f, hung %.2f, jolt %.1f g" % ["THROUGH" if r.through else "STUCK  ", r.far, r.time, r.slowest, r.out, r.sink, r.axle, r.clog, r.hung, r.jolt]

func run() -> void:
	var only := bot.arg("mudkinds"); main.menu._go(); bot.active = true; main.save.money = 20000; main.settings.fuel = false; main.settings.damage = false
	if only == "build_yard": build_yard(); get_tree().quit(); return
	if only in ["1", "yard"]: await yard()
	if only in ["1", "drive"]: await table_()
	if only in ["1", "tow"]: await tow()
	if only in ["1", "old"]: await old()
	if only in ["1", "free"]: await free_()
	print("MUD KINDS DONE"); DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()
func table_() -> void:
	for kind in Mud.NAMES.filter(func(k): return bot.arg("kind") == "" or k in bot.arg("kind").split(",")):
		for q in [["stock 4H", {}, 1], ["stock 4L", {}, 2], ["built 4H", BUILT, 1], ["built 4L", BUILT, 2]]:
			for go in [[2.0, 2.0], [6.0, 7.0]]:
				await pit(kind); await start("ridgeback", q[1], q[2], LANE[0] - HALF_WAY - 11.0); var r := await cross(go[0], go[1]); print("KIND %-12s %s at %.0f m/s: %s" % [kind, q[0], go[0], one(r)])
func free_() -> void:
	for kind in Mud.NAMES.filter(func(k): return bot.arg("kind") == "" or k in bot.arg("kind").split(",")):
		for q in [["stock", {}], ["built", BUILT]]:
			var row := []
			for id in (["ridgeback", "homesteader", "xj", "yj", "oldmule"] if bot.arg("truck") == "" else [bot.arg("truck")]):
				await pit(kind); await start(id, q[1], 1, LANE[0]); main.world.mud.smooth_out(); var deep := await dig_in(); main.truck.mode = 2; var n := await rock(); row.append("%s %.2f deep: %s" % [id, deep, "%d swings, %.0f s" % [n[0], n[1]] if n[0] > 0 else "NOT OUT"])
			print("FREE %-12s %s  %s" % [kind, q[0], ", ".join(row)])
		await pit(kind); await start("ridgeback", BUILT, 1, LANE[0]); await dig_in(); var t: Truck = main.truck; t.winch_point = Vector3(LANE[0] + 26.0, main.world.height(LANE[0] + 26.0, LANE[1]) + 0.8, LANE[1]); t.winch_on = true; t.winching = true; var time := 0.0
		while time < 30.0 and t.global_position.x < LANE[0] + HALF_WAY + 1.0: await get_tree().physics_frame; time += 1.0 / 120.0
		t.winching = false; t.winch_on = false; print("WINCH %-12s %s" % [kind, "out in %.1f s" % time if time < 30.0 else "NOT OUT, %.1f m" % (t.global_position.x - LANE[0])])

## The places of the normal map that changed their kind: the trail past them and the line right through them, both ways.
const OLD := {"Timber hole": ["sticky", 1, 44, 64, [[172, -248], [180, -245], [187, -242.7], [195, -241], [203, -241]]], "Swamp hole": ["puddle", 2, 60, 78, [[-284, -6], [-291, -2], [-296, 2], [-299, 9], [-302, 15], [-301, 22], [-300, 28]]], "Easy trail puddle": ["muddy_water", 0, 300, 320, []]}
func old() -> void:
	var m: Mud = main.world.mud
	for nm in OLD:
		var o: Array = OLD[nm]; var n: int = o[1]; var line := trail(n, o[2], o[3]); var said := []; var bad := []
		for way in ["on", "back"]:
			for q in [["trail stock", line, {}], ["hole stock", o[4], {}], ["hole built", o[4], BUILT]]:
				if q[1].is_empty(): continue
				var p: Array = q[1].duplicate(); if way == "back": p.reverse()
				fit(q[2]); var t: Truck = main.truck; t.mode = 2 if q[0].begins_with("hole") else 1; t.locked = q[2].has("lockers"); await at(p[0][0], p[0][1], p[1][0], p[1][1]); var r := await drive(p, 5.0, 40.0); var got: String = "%.0f s" % r.time
				if not r.done and q[0].begins_with("hole"):      # stuck in it: back out the way it came
					var s0 := t.global_position; t.brake = 0.6; var k := 0.0; var swings := 0
					while k < 60.0 and t.global_position.distance_to(s0) < 7.0: await secs(3.0); k += 3.0; swings += 1; t.brake = 0.0; t.throttle = 0.5; await secs(1.2); k += 1.2; t.throttle = 0.0; t.brake = 0.6
					idle(); got = "stuck at %.1f deep, out backwards after %d swings" % [r.sink, swings] if k < 60.0 else "NOT OUT"
				said.append("%s %s: %s" % [q[0], way, got]); if got == "NOT OUT" or not r.done and q[0].begins_with("trail"): bad.append(q[0] + " " + way)
		ok("%s is %s now, the trail is open and nobody stays in it" % [nm, o[0]], bad.is_empty(), "%s %s" % [bad, ", ".join(said)])
## Every trailer behind a built truck, and the No-Roll trucks, through the easy three and the milder sticky mud with some speed.
func tow() -> void:
	var haul: Haul = main.net.haul; var bad := []; var row := []
	for id in Trailer.TRAILERS:
		for kind in ["mud", "muddy_water", "puddle"]:
			await pit(kind); await start("ridgeback", BUILT, 2, LANE[0] - HALF_WAY - 9.0); haul._make_mine(id); haul.mine.follow(main.truck); await secs(1.0); var r := await cross(5.0, 6.0, 40.0); row.append("%s %s %.0f s" % [id, kind, r.time])
			if not r.through or haul.mine.tow != main.truck or r.jolt > 6.0: bad.append([id, kind, one(r)])
			haul.mine.free(); haul.mine = null
	ok("all %d trailers come along through 2, 3 and 4" % Trailer.TRAILERS.size(), bad.is_empty(), "%s %s" % [bad, row]); bad = []; row = []
	for id in ["k10_no_roll", "yj_no_roll"]:
		for kind in ["mud", "muddy_water", "puddle", "sticky"]:
			await pit(kind); await start(id, BUILT if kind == "sticky" else {}, 2, LANE[0] - HALF_WAY - 11.0); var r := await cross(6.0, 7.0, 40.0); row.append("%s %s %.0f s" % [id, kind, r.time]); if not r.through: bad.append([id, kind, one(r)])
	ok("the No-Roll trucks too", bad.is_empty(), "%s %s" % [bad, row])
# ---------- the test yard
const ROW := [["mud", "4  Mud"], ["muddy_water", "3  Muddy water"], ["puddle", "2  Thick puddle"], ["puddle_thick", "2  Thick puddle, worst"], ["sticky", "1  Deep sticky mud"], ["sticky_hard", "1  Deep sticky mud, worst"]]
const YARD_X := [-9.0, 3.0, 15.0, 27.0, 39.0, 51.0]
const YARD_Z := -63.0
## Writes maps/mud_yard, the map pack that the dev tools switch on: -- --mudkinds=build_yard. The ground there is made flat, and each pit is as long and as wide as the others.
func build_yard() -> void:
	var W: World = main.world; var m := W.mud; var p := MapPacks.fresh("Mud test yard"); p.id = "mud_yard"; p.author = "Hollow Ridge"; p.about = "Six pits side by side behind camp, one for each kind of mud. For choosing and tuning. Do not use it together with Penny Loop."
	var top := 0.0; var n := 0
	for x in range(-19, 62, 4): for z in range(-93, -32, 4): top += W.height(x, z); n += 1
	top = snappedf(top / n, 0.01); p.clear = [[0.0, -63.0, 40.0], [42.0, -63.0, 40.0]]
	var put := func(into: Dictionary, x: int, z: int, v: int) -> void:
		if v == 0: return
		var k := Vector2i(x / 16, z / 16); var a: PackedInt32Array = into.get(k, PackedInt32Array())
		if a.is_empty(): a.resize(256)
		a[(z % 16) * 16 + x % 16] = v; into[k] = a
	for z in range(450, 530):
		for x in range(480, 560):
			var wx := x * 2.0 - World.HALF; var wz := z * 2.0 - World.HALF; var out := Vector2(maxf(absf(wx - 21.0) - 40.0, 0.0), maxf(absf(wz + 63.0) - 28.0, 0.0)).length(); var f := 1.0 - smoothstep(0.0, 12.0, out); var i := z * World.N + x
			if f > 0.0: put.call(p.ground, x, z, roundi((top - W.h[i]) * 100.0 * f))
			for k in ROW.size():
				var far := maxf(absf(wz - YARD_Z) - PIT * 0.5 + 1.0, absf(wx - YARD_X[k]) - 3.0); var deep := roundi(float(DEEP[ROW[k][0]]) / m.full * 255.0 * (1.0 - smoothstep(-0.2, 1.8, far)))
				if deep > 0: put.call(p.mud, x, z, deep); if k > 0: p.mud_kinds[Vector2i(x, z)] = Mud.NAMES.find(ROW[k][0])
	for k in ROW.size(): p.things.append({"k": "sign", "t": "board", "at": [YARD_X[k] + 3.4, 0.0, -74.0], "q": [0.0, 1.0, 0.0, 0.0], "text": ROW[k][1]})
	print("YARD ", MapPacks.write(p, "res://maps"), " top %.2f, %d points of special mud, hash %s" % [top, p.mud_kinds.size(), MapPacks.hash_of(p)])
func yard() -> void:
	var m: Mud = main.world.mud; DevTools.jump(main, DevTools.YARD_AT, PI); await secs(1.5); var t: Truck = main.truck; ok("the dev tools open the mud yard", MapPacks.on().has("mud_yard") and main.packs.awake and Vector2(t.global_position.x - 21, t.global_position.z + 86).length() < 6.0 and t.global_basis.y.y > 0.97, str(t.global_position))
	var bad := []; var dry := []
	for k in ROW.size():
		var o := m.place(YARD_X[k], YARD_Z); var kind: String = ROW[k][0]; var want := Vector4(float(kind.begins_with("sticky")), float(kind.begins_with("puddle")), float(kind == "muddy_water"), float(kind in ["sticky_hard", "puddle_thick"]))
		if not o.is_equal_approx(want) or absf(m.hole(YARD_X[k], YARD_Z) - DEEP[kind]) > 0.01: bad.append([kind, o, m.hole(YARD_X[k], YARD_Z)])
		var wet: float = main.world.water_depth(Vector3(YARD_X[k], main.world.height(YARD_X[k], YARD_Z), YARD_Z)); dry.append(snappedf(wet, 0.01)); if (wet > 0.1) != (want.y + want.z > 0.0): bad.append([kind, "water", wet])
	ok("six pits, each its kind and depth, and water only where it belongs", bad.is_empty(), "%s water %s" % [bad, dry]); ok("six signs", main.packs.things.values().filter(func(o): return o.k == "sign").size() == 6)
	var stuck := []; var row := []
	for k in 4:      # plain mud, muddy water and both puddles: a plain truck, both ways
		for way in [1.0, -1.0]:
			fit({}); t = main.truck; t.mode = 1; await at(YARD_X[k], YARD_Z - way * 21.0, YARD_X[k], YARD_Z); var r := await drive([[YARD_X[k], YARD_Z - way * 21.0], [YARD_X[k], YARD_Z + way * 20.0]], 6.0, 30.0); row.append("%s %.1f s" % [ROW[k][0], r.time]); if not r.done: stuck.append([ROW[k][0], way, t.global_position.z])
	ok("a stock truck drives 2, 3 and 4 both ways with some speed", stuck.is_empty(), "%s   %s" % [stuck, row])
	MapPacks.set_on("mud_yard", false); main.packs.play(); ok("switched off, the field is as it was", m.place(15, YARD_Z) == Vector4.ZERO and m.hole(15, YARD_Z) == 0.0 and m.soups.is_empty() == m._home.values().all(func(v): return v < 3))
## Pictures of the yard: -- --mudpics=FOLDER   (--only=still,sticky,... for some)
func eye(nm: String, from: Vector3, to: Vector3, fov := 55.0) -> void: await snap(nm, Vector3(from.x, maxf(from.y, main.world.height(from.x, from.z) + 0.7), from.z), to, fov)
func shots(dir: String) -> void:
	_dir = dir; var only := bot.arg("only"); var want := func(n: String) -> bool: return only == "" or n in only.split(",")
	main.menu._go(); bot.active = true; main.settings.fuel = false; main.hud.modulate.a = 0.0; main.jobs.quiet = true; main.hour = 10.0; main._daylight(); DevTools.jump(main, DevTools.YARD_AT, PI); await secs(1.0); main.set_process(false); RenderingServer.render_loop_enabled = false; var g: float = main.world.height(21, -86)
	if want.call("still"):
		main.truck.place(Vector3(21, g + 1.0, -120), 0.0); await secs(0.5); await eye("yard_all", Vector3(21, g + 13, -98), Vector3(21, g, -62), 72.0); await eye("yard_low", Vector3(21, g + 2.2, -88), Vector3(21, g, -62), 85.0)
		for k in ROW.size(): await eye("still_" + ROW[k][0], Vector3(YARD_X[k] - 0.5, g + 1.9, YARD_Z - 11.5), Vector3(YARD_X[k], g - 0.4, YARD_Z - 2.0), 62.0)
	for k in ROW.size():
		var nm: String = ROW[k][0]
		if not want.call(nm): continue
		var x: float = YARD_X[k]; var up := BUILT if nm.begins_with("sticky") else {"lift": 1, "tires": 1}
		fit(up); var t: Truck = main.truck; t.mode = 2 if nm.begins_with("sticky") else 1; await at(x, YARD_Z - 18.0, x, YARD_Z); await drive([[x, YARD_Z - 18.0], [x, YARD_Z + 20.0]], 5.0, 12.0, -1.0, func() -> bool: return t.global_position.z > YARD_Z + 1.0); t.throttle = 0.6; await secs(0.15); var u := t.global_position
		await eye("drive_" + nm, near(Vector3(3.6, 0.9, -4.6)), u, 55.0); await eye("back_" + nm, near(Vector3(-1.6, 2.4, 8.5)), u + Vector3(0, -0.4, 1.0), 60.0); await eye("wheel_" + nm, near(Vector3(-2.9, 0.75, 2.9)), near(Vector3(-0.8, -0.35, 1.3)), 48.0)
		await snap("hood_" + nm, t.global_transform * Vector3(0, 0.95, -t.spec.base * 0.5 - 0.35), t.global_transform * Vector3(0, -0.7, -6.5), 75.0)
		if nm.begins_with("sticky"): fit({}); t = main.truck; t.mode = 1; await at(x, YARD_Z, x, YARD_Z + 8.0); t.throttle = 1.0; await secs(4.0); await eye("stuck_" + nm, near(Vector3(4.0, 1.2, 3.8)), t.global_position + Vector3.DOWN * 0.2, 55.0)
		idle(); main.truck.place(Vector3(21, g + 1.0, -120), 0.0); await secs(1.5); await eye("after_" + nm, Vector3(x + 1.5, g + 2.6, YARD_Z - 11.0), Vector3(x, g - 0.3, YARD_Z), 60.0)
	print("PICS DONE"); get_tree().quit()
