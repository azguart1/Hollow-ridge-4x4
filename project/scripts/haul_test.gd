class_name HaulTest
extends Node
## Checks for the trailer. test_driver.gd starts these: -- --haul (alone), -- --haul2=host and -- --haul2=ADDRESS (two players).
var main
var bot: TestDriver
var haul: Haul
var who := ""
var worst := {}                 # biggest numbers seen while driving, reset by each check

func ok(nm: String, good: bool, note := "") -> void: print("%sCHECK %s %s  %s" % [who, "ok  " if good else "FAIL", nm, note])
func ticks(n: int) -> void:
	for k in n: await get_tree().physics_frame
func secs(s: float) -> void: await ticks(int(s * 120.0))
func idle() -> void: var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false; t.winching = false
func put(x: float, z: float, yaw: float) -> void: idle(); main.truck.place(Vector3(x, main.world.height(x, z) + 0.8, z), yaw, main.world.normal(x, z))
func gap() -> float: return (haul.mine.tow.global_transform * Trailer.ball(haul.mine.tow)).distance_to(haul.mine.global_transform * haul.mine.coupler)
func bend() -> float: return rad_to_deg(main.truck.global_basis.z.angle_to(haul.mine.global_basis.z))
func watch() -> void:
	var m := haul.mine
	for q in [["gap", gap()], ["bend", bend()], ["lean", rad_to_deg(acos(clampf(m.global_basis.y.y, -1, 1)))], ["speed", m.linear_velocity.length()], ["spin", m.angular_velocity.length()]]: worst[q[0]] = maxf(worst.get(q[0], 0.0), q[1])
func _physics_process(_dt: float) -> void:      # after the haul has moved everything
	if haul == null or haul.mine == null: return
	var m := haul.mine; var r := haul.rider(m)
	if r and m.ease_in >= 1.0: worst.slip = maxf(worst.get("slip", 0.0), (m.global_transform.affine_inverse() * r.global_transform).origin.distance_to(m.off.origin))
func seen() -> String:
	var s := ""
	for k in worst: s += "%s %.2f  " % [k, worst[k]]
	return s
## Drive along a trail from point a to b. Returns [resets, seconds].
func tow(tr: int, a: int, b: int, fast: float) -> Array:
	var t: Truck = main.truck; var i := a + 1; var last := t.global_position; var stuck := 0.0; var helps := 0; var time := 0.0; worst = {}
	while i < b and time < 900.0:
		await get_tree().physics_frame; time += 1.0 / 120.0; watch(); var p := t.global_position
		while i < b and Vector2(main.pt(tr, i).x - p.x, main.pt(tr, i).z - p.z).length() < 6.0: i += 1
		var loc := t.global_transform.affine_inverse() * (main.pt(tr, i) as Vector3); t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1)
		var d1: Vector3 = (main.pt(tr, i + 3) - main.pt(tr, i)).normalized(); var d0: Vector3 = (main.pt(tr, i) - main.pt(tr, i - 3)).normalized(); var want := fast / (1.0 + (1.0 - d1.dot(d0)) * 7.0); var v := t.speed()
		t.throttle = clampf((want - v) * 0.7 + 0.12, 0, 1) if v < want else 0.0; t.brake = clampf((v - want - 1.0) * 0.5, 0, 0.8) if v > 1.0 else 0.0; stuck += 1.0 / 120.0
		if p.distance_to(last) > 2.0: last = p; stuck = 0.0
		if stuck > 1.5 and t.mode == 1: t.mode = 2
		elif t.mode == 2 and v > 4.0 and fast > 5.0: t.mode = 1
		if stuck > 12.0: helps += 1; stuck = 0.0; print("   stuck at ", i, "  damage %.2f fuel %.2f gas %.2f brake %.2f hand %s flooded %s reverse %s gear %d mode %d frozen %s " % [t.damage, t.fuel, t.throttle, t.brake, t.handbrake, t.flooded, t.reverse, t.gear, t.mode, t.freeze], " bend %.0f lean %.0f v %.2f" % [bend(), worst.lean, v], " pitch %.2f " % -t.global_basis.z.y, t.wheels.map(func(w): return "%d/%.1f" % [w.load, w.slip]), " hull hits truck %d trailer %d" % [t.get_contact_count(), haul.mine.get_contact_count()], touching(haul.mine)); on_trail(tr, i)
	idle(); return [helps, time]
func touching(m: Trailer) -> Array:
	var st := PhysicsServer3D.body_get_direct_state(m.get_rid()); var out := []
	for k in st.get_contact_count(): out.append("shape %d at %s" % [st.get_contact_local_shape(k), (m.global_transform.affine_inverse() * (st.get_contact_local_position(k))).snapped(Vector3.ONE * 0.1)])
	return out
func on_trail(tr: int, i: int) -> void: idle(); var a: Vector3 = main.pt(tr, i); var b: Vector3 = main.pt(tr, i + 2); main.truck.place(a + Vector3.UP * 0.9, atan2(a.x - b.x, a.z - b.z), main.world.normal(a.x, a.z))
## Up the ramps under its own power, starting behind the trailer and a bit to one side. True when all four wheels are on.
func climb(tr: Trailer, side: float, gas := 0.4, secs_ := 25.0) -> bool:
	var t: Truck = main.truck; idle(); t.mode = 2; var p := tr.global_transform * Vector3(side, 0, 9.0); put(p.x, p.z, atan2(tr.global_basis.z.x, tr.global_basis.z.z)); await secs(1.5); var time := 0.0
	while time < secs_:
		await get_tree().physics_frame; time += 1.0 / 120.0; var z := (tr.global_transform.affine_inverse() * t.global_position).z; var want := clampf(z * 0.9 + 0.3, 0.0, 1.6)
		t.throttle = gas if t.speed() < want else 0.0; t.brake = 0.0; t.steer_in = haul.guide(0.0)
		if z < 0.1: break
	idle(); await secs(1.5); climb_note = "%.1f s, %.2f m off centre" % [time, absf((tr.global_transform.affine_inverse() * t.global_position).x)]
	return haul.on_deck(t)[0] == tr and haul.on_deck(t)[1] == 4
var climb_note := ""
func back_off(tr: Trailer, secs_ := 15.0) -> bool:
	var t: Truck = main.truck; idle(); t.mode = 2; var time := 0.0
	while time < secs_ and (tr.global_transform.affine_inverse() * t.global_position).z < 7.5:
		await get_tree().physics_frame; time += 1.0 / 120.0; t.throttle = 0.0; t.brake = 0.4 if t.speed() > -1.5 else 0.0; t.steer_in = haul.guide(0.0)
	idle(); await secs(1.0); return haul.on_deck(t)[0] == null and t.global_basis.y.y > 0.9
func back_to_hitch() -> bool:
	var m := haul.mine; var time := 0.0; var t: Truck = main.truck; var p := m.global_transform * Vector3(0.25, 0, -12.0); put(p.x, p.z, atan2(m.global_basis.z.x, m.global_basis.z.z)); await secs(1.0); t.mode = 1
	while time < 20.0 and not (haul._can_hitch(t) and (t.global_transform * Trailer.ball(t)).distance_to(m.global_transform * m.coupler) < 0.7): await get_tree().physics_frame; time += 1.0 / 120.0; t.brake = 0.3 if t.speed() > -1.0 else 0.0
	idle(); await secs(0.5); return haul._can_hitch(t)

func solo() -> void:
	main.menu._go(); bot.active = true; haul = main.net.haul; main.save.money = 9000; main.save.owned = Truck.TRUCKS.keys(); idle(); await secs(1.0)
	haul.buy(); var m := haul.mine; m.contact_monitor = true; m.max_contacts_reported = 8; main.truck.contact_monitor = true; main.truck.max_contacts_reported = 8; ok("buying it", m != null and int(main.save.money) == 5500); await secs(3.0); var p := m.global_position; await secs(5.0)
	ok("stands still on its jack", p.distance_to(m.global_position) < 0.02 and m.global_basis.y.y > 0.99, "moved %.3f m, level %.3f, deck %.2f m up" % [p.distance_to(m.global_position), m.global_basis.y.y, m.global_position.y + m.top - main.world.height(p.x, p.z)])
	ok("backing up to it brings the hint", await back_to_hitch() and "hitch the trailer" in haul._hint(), haul._hint())
	haul.press(KEY_G); await secs(2.0); ok("hitches", m.tow == main.truck and gap() < 0.03, "%.3f m between ball and coupler" % gap()); p = m.global_position; await secs(4.0); ok("hitched and still", p.distance_to(m.global_position) < 0.02)
	# towing
	on_trail(0, 14); await secs(2.0); var r: Array = await tow(0, 14, 395, 9.0); ok("tows the empty trailer round Lakeshore Loop", r[0] == 0 and worst.gap < 0.08 and worst.lean < 40, "%.0f s, %d resets, %s damage %.2f" % [r[1], r[0], seen(), main.truck.damage]); main.truck.damage = 0.0
	put(30, -95, PI * 0.5); await secs(2.0); var a: Vector3 = main.truck.global_position; var t: Truck = main.truck; worst = {}
	for k in 600: await get_tree().physics_frame; watch(); t.brake = 0.35 if t.speed() > -2.0 else 0.0
	ok("backs up", a.distance_to(t.global_position) > 5.0 and worst.gap < 0.06, "%.1f m, %s" % [a.distance_to(t.global_position), seen()]); idle(); await secs(1.0)
	put(30, -95, PI * 0.5); await secs(2.0); worst = {}
	for k in 1200: await get_tree().physics_frame; watch(); t.steer_in = 1.0; t.brake = 0.45 if t.speed() > -2.5 else 0.0
	ok("jackknifes without blowing up", worst.bend > 40.0 and worst.gap < 0.12 and worst.speed < 8.0 and m.global_basis.y.y > 0.85, seen() + "damage %.2f" % t.damage); idle(); await secs(1.0)
	var end := m.global_position; t.mode = 1; t.throttle = 0.5; await secs(4.0); ok("and pulls straight again", bend() < 35.0 and end.distance_to(m.global_position) > 3.0, "bend %.0f" % bend()); idle()
	# on a slope
	var hi := 20
	for i in range(20, 700):
		if main.pt(5, i + 2).y - main.pt(5, i - 2).y > main.pt(5, hi + 2).y - main.pt(5, hi - 2).y: hi = i
	on_trail(5, hi); await secs(3.0); p = m.global_position; await secs(4.0); ok("truck holds the trailer on a hill", p.distance_to(m.global_position) < 0.1, "moved %.3f m, slope %.2f" % [p.distance_to(m.global_position), -m.global_basis.z.y])
	haul.press(KEY_G); await secs(2.0); p = m.global_position; t.place(main.pt(5, hi + 6) + Vector3.UP, 0.0); await secs(8.0); ok("unhitched on a hill it stays put", m.tow == null and p.distance_to(m.global_position) < 0.1, "moved %.3f m, slope %.2f" % [p.distance_to(m.global_position), -m.global_basis.z.y])
	# every truck up the ramps, onto a trailer that stands on its own
	haul.bring_back(); m.put_on_ground(30, -108, PI); await secs(2.0)
	for id in Truck.TRUCKS:
		main.save.truck = id; main.save.up = {}; main.respawn_truck(false); t = main.truck
		if m.ramps_down: haul._ramps(false); await secs(2.0)
		var q := m.global_transform * Vector3(0, 0, 9); put(q.x, q.z, PI); await secs(0.5)
		var hint := haul._hint(); haul.press(KEY_J); await secs(2.0); var up: bool = await climb(m, 0.2); ok(id + " drives up the ramps", up and "lower the ramps" in hint, climb_note); ok(id + " sits still up there", _speed_on(t, m) < 0.05 and "strap" in haul._hint(), haul._hint())
		var level := m.global_basis.y.y; ok(id + " backs off again", await back_off(m) and t.damage < 0.01, "damage %.2f, deck level %.3f" % [t.damage, level])
	for id in Truck.TRUCKS:
		main.save.truck = id; main.save.up = {id: {"lift": 3, "tires": 3}}; main.respawn_truck(false); t = main.truck; ok(id + " lifted, on big tires, too", await climb(m, -0.2), climb_note); await back_off(m)
	# two trucks: tow with the K10, haul the Homesteader
	main.save.truck = "ridgeback"; main.save.up = {"ridgeback": {"engine": 1, "tires": 1}}; main.respawn_truck(true); t = main.truck; haul._ramps(false); await secs(2.0); await back_to_hitch(); haul.press(KEY_G); await secs(2.0); ok("hitched again", m.tow == t)
	put(30, -100, PI); await secs(2.0); haul.leave_it = true; haul.pick("homesteader"); main.save.truck = "homesteader"; main.respawn_truck(true); await secs(2.0)
	ok("the old truck stays outside with the trailer on", haul.parked == t and t.id == "ridgeback" and main.truck != t and m.tow == t and main.truck.id == "homesteader"); ok("N goes back to it", haul.can_swap()); haul.press(KEY_N); ok("switched", main.truck == t and main.save.truck == "ridgeback" and haul.parked.id == "homesteader")
	put(30, -100, PI); await secs(2.0); haul.press(KEY_J); await secs(2.0); ok("ramps work from the towing truck", m.ramp > 0.99); haul.press(KEY_N); await secs(0.2); var car: Truck = main.truck; ok("loads the second truck", await climb(m, 0.15), climb_note)
	var m0 := m.mass; haul.press(KEY_K); await secs(1.0); ok("straps it down, and it weighs", m.load == -2 and absf(m.mass - m0 - car.mass) < 1.0 and m.straps != null, "%d kg" % int(m.mass)); haul.press(KEY_N); await secs(0.2); ok("back in the K10", main.truck == t and m.load == -1); haul.press(KEY_J); await secs(1.5)
	p = m.global_position; await secs(3.0); ok("loaded and still", p.distance_to(m.global_position) < 0.02, "deck sits %.2f m up" % (m.global_position.y + m.top - main.world.height(p.x, p.z)))
	on_trail(1, 14); await secs(2.0); t.mode = 1; r = await tow(1, 14, 241, 8.0); ok("hauls it all along Timber Run", r[0] <= 1 and worst.gap < 0.1 and worst.slip < 0.02 and worst.lean < 45, "%.0f s, %d resets, %s damage %.2f" % [r[1], r[0], seen(), t.damage])
	on_trail(3, 40); await secs(2.0); t.mode = 2; r = await tow(3, 40, 90, 3.5); ok("and over Boulder Alley's rocks", worst.gap < 0.12 and worst.slip < 0.02 and m.load == -1, "%.0f s, %d resets, %s damage %.2f" % [r[1], r[0], seen(), t.damage]); t.damage = 0.0
	put(20, -100, -PI * 0.5); await secs(2.0); t.mode = 1; worst = {}
	for k in 1500: await get_tree().physics_frame; watch(); t.throttle = 0.7 if t.speed() < 9.0 else 0.0; t.steer_in = 1.0 if (k / 150) % 2 else -1.0
	idle(); t.brake = 1.0; await secs(1.0); idle(); await secs(2.0); ok("hard turns at speed", m.global_basis.y.y > 0.9 and worst.slip < 0.02 and worst.gap < 0.1, seen())
	# save and load with the load on
	bot.active = false; main.store(); var kept := FileAccess.get_file_as_string(main.path(0)); main._load(); main.respawn_truck(true); haul.load_rig(); bot.active = true; m = haul.mine; idle(); await secs(3.0); t = main.truck
	ok("save and load keeps trailer, second truck and straps", m != null and m.tow == t and m.load == -1 and haul.parked.id == "homesteader" and haul.rider(m) == haul.parked and m.global_basis.y.y > 0.95 and gap() < 0.03, "%d byte save" % kept.length())
	# take it off again
	put(30, -100, PI); await secs(2.0); haul.press(KEY_J); await secs(1.5); haul.press(KEY_N); car = main.truck; haul.press(KEY_K); await secs(1.0); ok("straps come off", m.load == 0 and m.straps == null and absf(m.mass - m.empty) < 1.0 and not car.freeze); ok("backs off by itself", await back_off(m), "damage %.2f" % car.damage)
	# no straps
	await climb(m, 0.0); haul.press(KEY_N); await secs(0.2); t = main.truck; haul.press(KEY_J); await secs(1.5); t.mode = 1; var o0 := m.global_transform.affine_inverse() * car.global_position; var top := 0.0
	for k in 960: await get_tree().physics_frame; t.throttle = 0.35 if t.speed() < 5.0 else 0.0; top = maxf(top, t.speed())
	idle(); await secs(2.0); var o1 := m.global_transform.affine_inverse() * car.global_position; ok("a gentle drive without straps is survivable", o1.distance_to(o0) < 1.0, "slid %.2f m, %.1f m/s" % [o1.distance_to(o0), top])
	on_trail(1, 40); await secs(3.0); car.place(m.global_transform * Vector3(0, 0.75, 0.0), t.global_rotation.y); await secs(2.0); o0 = m.global_transform.affine_inverse() * car.global_position; r = await tow(1, 40, 120, 11.0); await secs(2.0); o1 = m.global_transform.affine_inverse() * car.global_position; print("   note: a fast drive on Timber Run without straps slid it %.2f m" % o1.distance_to(o0))
	# teleports
	haul.put_away(); main.to_camp(); await secs(2.0); ok("tow to camp brings the trailer along", m.tow == t and gap() < 0.03 and m.global_position.distance_to(t.global_position) < 9.0); on_trail(1, 60); await secs(2.0)
	t.move_to = Transform3D(Basis(Vector3.BACK, PI), t.global_position + Vector3.UP); await secs(4.0); main.recover(); await secs(3.0); ok("R rights the truck and the trailer", t.global_basis.y.y > 0.8 and m.global_basis.y.y > 0.8 and gap() < 0.03, "truck %.2f trailer %.2f" % [t.global_basis.y.y, m.global_basis.y.y])
	haul.press(KEY_G); put(30, -119, PI); m.put(Transform3D(Basis(Vector3.BACK, PI), Vector3(30, main.world.height(30, -108) + 1.2, -108))); await secs(3.0); put(30, -100, PI); await secs(0.3); var h := haul._hint(); haul.press(KEY_G); await secs(2.0); ok("a rolled trailer can be put back", "back on its wheels" in h and m.global_basis.y.y > 0.98, h)
	# through the side is not a way on
	put(38, -108, PI * 0.5); await secs(1.0); t.mode = 2; t.throttle = 0.35; await secs(4.0); idle(); ok("no driving through the side", haul.on_deck(t)[1] == 0 and t.global_basis.y.y > 0.8 and m.global_basis.y.y > 0.9, "truck at %.1f m, up %.2f" % [(m.global_transform.affine_inverse() * t.global_position).x, t.global_basis.y.y])
	# every truck can tow, also when the garage hands us a different one with the trailer on
	if haul.parked: haul.put_away()
	main.save.up = {}; main.save.truck = "ridgeback"; main.respawn_truck(true); haul.bring_back(); await secs(1.0); await back_to_hitch(); haul.press(KEY_G); await secs(1.5)
	for id in Truck.TRUCKS:
		if id == "ridgeback": print("   note: %d%% fuel left after all of the above" % (main.truck.fuel * 100)); main.truck.fuel = 1.0
		haul.pick(id); main.save.truck = id; main.respawn_truck(true); await secs(2.0); t = main.truck; var fits := m.tow == t and gap() < 0.03 and absf(m.global_basis.z.y) < 0.06; var nose := m.global_basis.z.y; on_trail(1, 20); await secs(2.0); t.mode = 1; r = await tow(1, 20, 60, 7.0)
		ok(id + " tows it up the hill", fits and r[0] <= 1 and worst.gap < 0.08 and worst.bend < 45, "%.0f s, deck tilt %.3f, %s" % [r[1], nose, seen()] + ("  %d resets" % r[0] if r[0] > 0 else ""))      # another processor rounds a little differently, and the test driver is easily stuck
	# fuel
	main.settings.fuel = true; main.save.truck = "ridgeback"; main.save.fuel = {}; main.respawn_truck(true); haul.leave_it = true; haul.pick("xj"); main.save.truck = "xj"; main.respawn_truck(true); await secs(1.0); var idle_tank := haul.parked.fuel; haul.parked.throttle = 0.5; await secs(5.0); haul.parked.throttle = 0.0; ok("a parked truck burns no fuel", haul.parked.fuel == idle_tank and main.truck.fuel < 1.0, "driven one %.4f, parked one %.4f" % [main.truck.fuel, haul.parked.fuel])
	haul.parked.fuel = 0.4; haul.press(KEY_N); haul.press(KEY_N); haul.put_away(); main.save.truck = "ridgeback"; main.respawn_truck(true); ok("each truck keeps its own tank through all that", absf(main.truck.fuel - 0.4) < 0.01, "%.2f" % main.truck.fuel)
	# controller: one button, tap or hold
	t = main.truck; haul.bring_back(); await secs(1.0); await back_to_hitch(); bot.active = false
	var pad := func(hold: float) -> void:
		for down in [true, false]:
			var e := InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_DPAD_RIGHT; e.pressed = down; e.pressure = float(down); Input.parse_input_event(e); await secs(hold if down else 0.2)
	await pad.call(0.1); var a1 := m.tow == t; await secs(1.0); h = haul._hint(); await pad.call(0.1); var a2 := m.ramps_down; await secs(1.5); await pad.call(0.1); var a3 := not m.ramps_down; await secs(1.5); await pad.call(0.8); ok("D-pad right hitches, works the ramps, and unhitches when held", a1 and a2 and a3 and m.tow == null, "%s %s %s  %s" % [a1, a2, a3, h]); bot.active = true
	# trailer folders
	var root := "user://trailer_test"; var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://trailers/car_hauler/trailer.json")); good.id = "fine"; var broken := {"list": "[1]", "broken": "{ nope", "fine": JSON.stringify(good)}
	for q in [["id", "../x"], ["price", "free"], ["mass", -4], ["deck", 3], ["axles", []], ["axles", ["a"]], ["coupler", [0, 0, 1]], ["wheels", {}], ["ramps", {"length": 900}]]: var d := good.duplicate(true); d[q[0]] = q[1]; broken["bad%d" % broken.size()] = JSON.stringify(d)
	for k in broken: DirAccess.make_dir_recursive_absolute(root + "/" + k); FileAccess.open(root + "/" + k + "/trailer.json", FileAccess.WRITE).store_string(broken[k])
	var list := {}; TrailerLibrary.read_root(root, list); ok("%d broken trailer folders are skipped, the good one is read" % (broken.size() - 1), list.keys() == ["fine"], str(list.keys()))
	for k in broken: DirAccess.remove_absolute(root + "/" + k + "/trailer.json"); DirAccess.remove_absolute(root + "/" + k)
	DirAccess.remove_absolute(root)
	# old saves
	main.save = main.fresh(); main.save.erase("trailer"); main.save.erase("parked"); haul.load_rig(); ok("an old save loads with no trailer", haul.mine == null and haul.parked == null)
	for bad in [{"own": true, "loaded": true, "spot": ["x"]}, {"own": 1}, [], "yes", null]: main.save.trailer = bad; main.save.parked = {"truck": "nope"}; haul.load_rig()
	ok("damaged save data does no harm", haul.parked == null); await secs(0.5); get_tree().quit()
func _speed_on(t: Truck, m: Trailer) -> float: return (t.linear_velocity - m.speed_at(t.global_position)).length()

## Two players: the host owns the trailer, Ben brings the truck. Run at normal speed, best through a slow connection.
func duo() -> void:
	var host := bot.arg("haul2") == "host"; who = "Host: " if host else "Ben:  "; var net: Net = main.net; var t: Truck = main.truck; haul = net.haul; bot.active = true; main.settings.name = "Aram" if host else "Ben"
	var wait := func(s: float) -> void: await get_tree().create_timer(s).timeout
	var sync := func(n: int) -> void: idle(); net.rpc("_test_step", n); ok("step %d" % n, await bot.until(func(): return net.test_step >= n, 90.0)) if n == 1 else await bot.until(func(): return net.test_step >= n, 90.0); step_ = n; await wait.call(0.4)
	if host: main.save.money = 9000; main.save.up = {"ridgeback": {"engine": 1, "tires": 1}}; main.respawn_truck(true); haul.buy(); haul.mine.put_on_ground(30, -108, PI); main.menu._host()
	else: main.save.truck = "homesteader"; main.save.owned = ["ridgeback", "homesteader"]; main.respawn_truck(true); main.menu._go(); net.join(bot.arg("haul2"))
	await bot.until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 40.0); await sync.call(1)
	if not host: await bot.until(func(): return haul.trailers().size() == 1, 10.0)
	ok("both have a trailer to look at", haul.trailers().size() == 1); var m: Trailer = haul.trailers()[0]; var g: Truck = net.ghosts.values()[0]; var other: int = net.ghosts.keys()[0]
	var rel := func(x: Truck) -> Vector3: return m.global_transform.affine_inverse() * x.global_position
	# hitch, ramps, friend drives on
	if host: await back_to_hitch(); haul.press(KEY_G); await wait.call(1.5); put(30, -95, PI); await wait.call(2.0)
	await sync.call(2); await wait.call(1.0); ok("trailer behind the truck on both screens", m.tow != null and gap_of(m) < 0.05, "%.3f m gap" % gap_of(m))
	if not host:
		var p := m.global_transform * Vector3(0.1, 0, 9.0); put(p.x, p.z, atan2(m.global_basis.z.x, m.global_basis.z.z)); await wait.call(1.5); var h := haul._hint(); haul.press(KEY_J); ok("friend can lower the ramps", await bot.until(func(): return m.ramp > 0.98, 8.0) and "lower the ramps" in h, h)
	await sync.call(3); ok("ramps are down on both screens", m.ramps_down and m.ramp > 0.9)
	if not host: ok("friend drives up", await climb(m, 0.12, 0.4, 25.0), climb_note); worst = {}; var o: Vector3 = rel.call(t); await wait.call(4.0); ok("friend stands still on the deck", o.distance_to(rel.call(t)) < 0.03, "crept %.3f m" % o.distance_to(rel.call(t)))
	await sync.call(4); await wait.call(1.0);
	if host: ok("owner sees who can be strapped", haul.loose(m) == other and "Ben" in haul._hint(), haul._hint())
	else: ok("friend is told how", "strap" in haul._hint(), haul._hint()); await wait.call(3.0); haul.press(KEY_K)
	ok("strapped on both screens", await bot.until(func(): return m.load == other if host else haul.riding(), 8.0)); await wait.call(1.5)
	if host: ok("the owner's PC carries the weight", absf(m.mass - m.empty - g.mass) < 1.0, "%d kg" % int(m.mass)); haul.press(KEY_J)
	else: ok("friend's truck is held", t.freeze and "Strapped" in haul._hint(), haul._hint())
	await sync.call(5); await wait.call(1.0)
	# over rough ground
	var spots := []; var far := 0.0; var jump := 0.0; var was := Vector3.INF; var ride: Truck = g if host else t; var start := ride.global_position; var t1 := Time.get_ticks_usec(); var stepped := 0.0; var count := 0
	if host: on_trail(1, 30); await wait.call(2.0); drive_done = false; drive_note = []; _drive(1, 30, 75, 6.5)
	else: await wait.call(2.0)
	start = ride.global_position; var stop := Time.get_ticks_msec() + 100000; var last_pos := ride.global_position; var last_t := Time.get_ticks_usec(); var moved := Time.get_ticks_msec()
	while Time.get_ticks_msec() < stop and not (drive_done if host else ride.last_vel.length() < 0.05 and Time.get_ticks_msec() - moved > 4000 and far > 60.0):
		await get_tree().process_frame; var here: Vector3 = rel.call(ride); far = maxf(far, ride.global_position.distance_to(start)); spots.append(here.distance_to(m.off.origin)); var now := Time.get_ticks_usec(); var dt := (now - last_t) / 1e6
		if ride.last_vel.length() > 0.1: moved = Time.get_ticks_msec()
		if dt < 0.05: var off_ := (ride.global_position - last_pos - ride.last_vel * dt).length(); stepped += off_; count += 1; jump = maxf(jump, off_)
		last_pos = ride.global_position; last_t = now
	ok("rides along for more than 100 m", far > 100.0, "%.0f m, %s" % [far, str(drive_note)]); ok("never leaves its spot on the deck", spots.max() < 0.02, "at most %.3f m off" % spots.max()); ok("moves smoothly", stepped / maxi(count, 1) < 0.04, "%.1f mm a frame, worst %.2f m" % [stepped / maxi(count, 1) * 1000, jump])
	await sync.call(6); await wait.call(1.5); net.rpc("_test_spot", rel.call(ride), ride.global_position); await bot.until(func(): return net.has_meta("spot"), 8.0); var sp: Array = net.get_meta("spot", [Vector3.INF, Vector3.INF])
	ok("both PCs agree where it is", sp[0].distance_to(rel.call(ride)) < 0.03 and sp[1].distance_to(ride.global_position) < 0.1, "%.3f m on the deck, %.3f m in the world" % [sp[0].distance_to(rel.call(ride)), sp[1].distance_to(ride.global_position)])
	# teleport with the friend on, then let go and drive off
	if host: main.to_camp(); put(30, -95, PI)
	await sync.call(7); await wait.call(2.0); ok("towed to camp together", rel.call(ride).distance_to(m.off.origin) < 0.02 and ride.global_position.distance_to(Vector3(30, ride.global_position.y, -102)) < 6.0 and ride.global_basis.y.y > 0.95, "%.1f m from the spot" % ride.global_position.distance_to(Vector3(30, ride.global_position.y, -102)))
	if host: haul.press(KEY_K); await wait.call(0.5); haul.press(KEY_J)
	await sync.call(8); await wait.call(2.5); ok("owner can let go", m.load == 0 and not t.freeze and m.straps == null)
	if not host: ok("friend drives off", await back_off(m), "damage %.2f" % t.damage); await wait.call(1.0)
	await sync.call(9)
	# R while strapped
	if not host: ok("up again", await climb(m, 0.0), climb_note)
	await sync.call(10); await wait.call(1.0); var loose0: Vector3 = rel.call(t); var from_ := m.global_position      # a slow drive without straps
	if host:
		for k in 600: await get_tree().physics_frame; t.throttle = 0.35 if t.speed() < 3.0 else 0.0
	else: await wait.call(5.0)
	idle(); await wait.call(3.0); ok("a slow drive without straps works together", m.global_position.distance_to(from_) > 4.0 and (host or loose0.distance_to(rel.call(t)) < 1.0 and haul.on_deck(t)[1] == 4), "%.1f m, slid %.2f m" % [m.global_position.distance_to(from_), 0.0 if host else loose0.distance_to(rel.call(t))]); await sync.call(11); await wait.call(0.5)
	if host: haul.press(KEY_K)
	await bot.until(func(): return m.load != 0, 6.0); await wait.call(1.5)
	if not host: ok("riding again", t.freeze); main.to_camp(); await wait.call(2.0); ok("towing yourself to camp takes you off", not t.freeze and not haul.riding() and t.global_position.distance_to(m.global_position) > 5.0)
	else: ok("the owner notices they left", await bot.until(func(): return m.load == 0 and m.mass == m.empty, 8.0))
	await sync.call(12)
	# nudge the parked trailer
	if host: haul.press(KEY_J); await wait.call(1.5); haul.press(KEY_G); await wait.call(0.5); put(60, -110, 0.0)
	await sync.call(13); await wait.call(1.0); var p0 := m.global_position; var fast := 0.0
	if not host: var side := m.global_transform * Vector3(7, 0, 0); put(side.x, side.z, atan2(m.global_basis.x.x, m.global_basis.x.z)); await wait.call(1.0); t.mode = 2; t.throttle = 0.6
	for k in 500: await get_tree().physics_frame; fast = maxf(fast, maxf(t.linear_velocity.length(), m.ground_speed()))
	idle(); await wait.call(1.0); ok("a friend's truck bumps the trailer instead of driving through", haul.on_deck(t)[1] == 0 and fast < 8.0 and m.global_basis.y.y > 0.9 and (host or absf(rel.call(t).x) > 1.7), "trailer moved %.2f m, top speed %.1f" % [p0.distance_to(m.global_position), fast])
	# switch trucks while together, then one leaves while strapped
	if not host:
		main.to_camp(); await wait.call(0.5); haul.leave_it = true; haul.pick("ridgeback"); main.save.truck = "ridgeback"; main.respawn_truck(true); t = main.truck; await wait.call(1.5); haul.swap(); t = main.truck; await wait.call(0.5)
	await sync.call(14); await wait.call(1.5)
	if host: ok("friend's parked truck shows up", haul.rigs.has(other) and haul.rigs[other].truck != null and haul.rigs[other].truck.id == "ridgeback" and net.ghosts[other].id == "homesteader"); m.put_on_ground(19, -98, PI); haul._ramps(true)
	else: ok("friend has two trucks", haul.parked != null and t.id == "homesteader")
	await sync.call(15); await wait.call(1.5)
	if not host: ok("up once more", await climb(m, 0.0), climb_note); haul.press(KEY_K); await bot.until(func(): return haul.riding(), 6.0)
	await sync.call(16); await wait.call(1.0); ok("strapped once more", m.load != 0)
	if host:
		await bot.until(func(): return net.ghosts.is_empty(), 20.0); await wait.call(0.5); ok("friend quits while strapped: trailer is empty again", m.load == 0 and m.mass == m.empty and m.linear_velocity.length() < 0.5 and m.global_basis.y.y > 0.95 and haul.rigs.is_empty())
		await bot.until(func(): return net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 40.0); g = net.ghosts.values()[0]; other = net.ghosts.keys()[0]
	else:
		await wait.call(2.0); net.leave(); await wait.call(2.0); ok("quitting while strapped sets us down gently", not t.freeze and t.global_basis.y.y > 0.9 and t.linear_velocity.length() < 0.5 and t.damage < 0.3 and haul.rigs.is_empty(), "damage %.2f" % t.damage)
		haul.put_away(); net.join(bot.arg("haul2")); await bot.until(func(): return net.on and haul.trailers().size() == 1, 30.0); m = haul.trailers()[0]
	net.test_step = 0; await wait.call(4.0); net.rpc("_test_step", 17); await bot.until(func(): return net.test_step >= 17, 30.0); await wait.call(1.0)
	if not host: ok("back on after joining again", await climb(m, 0.0), climb_note); haul.press(KEY_K); await bot.until(func(): return haul.riding(), 6.0)
	await bot.until(func(): return m.load != 0, 40.0); await wait.call(1.5)
	if host: ok("strapped for the last time", m.load == other); await wait.call(1.0); net.leave(); await wait.call(1.0); ok("host leaves: our trailer stays, empty", haul.mine == m and m.load == 0 and m.mass == m.empty and m.global_basis.y.y > 0.95)
	else: ok("strapped for the last time", t.freeze); await bot.until(func(): return not net.on, 30.0); await wait.call(2.0); ok("host gone while strapped: set down gently", not t.freeze and t.global_basis.y.y > 0.9 and t.linear_velocity.length() < 0.5 and haul.trailers().is_empty(), "damage %.2f" % t.damage)
	print(who, "done"); get_tree().quit()
var step_ := 0
var drive_done := true
var drive_note := []
func _drive(tr: int, a: int, b: int, fast: float) -> void: drive_note = await tow(tr, a, b, fast); main.truck.handbrake = true; await secs(1.0); drive_done = true
func gap_of(m: Trailer) -> float: return (m.tow.global_transform * Trailer.ball(m.tow)).distance_to(m.global_transform * m.coupler)

## Pictures for checking the look: -- --haulpics=FOLDER
func pictures(dir: String) -> void:
	main.menu._go(); bot.active = true; haul = main.net.haul; main.save.owned = Truck.TRUCKS.keys(); main.save.money = 9000; main.hour = 10.5; main.hud._left = 0.0
	haul.buy(); var m := haul.mine; main.hud._left = 0.0; RenderingServer.render_loop_enabled = false      # drawing is slow on a computer without a graphics card
	var snap := func(nm: String, at := Vector3.INF, look := Vector3.ZERO, fov := 45.0) -> void:      # `at` and `look` are in the trailer's space. Without them: the player's own view
		main.set_process(at == Vector3.INF); main.hud.modulate.a = 1.0 if at == Vector3.INF else 0.0
		if at != Vector3.INF: main.cam.fov = fov; main.cam.global_position = m.global_transform * at; main.cam.look_at(m.global_transform * look)
		RenderingServer.render_loop_enabled = true
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; RenderingServer.render_loop_enabled = false; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); print("shot ", nm); main.set_process(true)
	put(30, -108, PI); haul.press(KEY_G); m.put_on_ground(30, -115, PI); await secs(1.0); m.hitch(main.truck); await secs(2.0); main.hud._left = 0.0
	await snap.call("hitched", Vector3(-7.0, 2.6, -7.5), Vector3(0, 0.3, -2.5)); await snap.call("coupler", Vector3(-1.7, 1.0, -5.4), Vector3(0, 0.1, -4.1)); await snap.call("wheels", Vector3(-4.0, 0.7, 2.6), Vector3(-0.6, 0.1, 0.6)); await snap.call("player_view")
	haul.pick("homesteader"); haul.leave_it = true; haul.pick("homesteader"); main.save.truck = "homesteader"; main.respawn_truck(false); var t: Truck = main.truck; haul._ramps(true); put(30, -128, PI); await secs(2.5); main.hud._left = 0.0
	await snap.call("ramps", Vector3(-4.5, 1.9, 7.5), Vector3(0, 0.1, 2.6)); await snap.call("ramp_end", Vector3(-3.4, 0.3, 4.9), Vector3(-0.6, 0.0, 3.8)); await climb(m, 0.0, 0.4, 0.01)
	t.mode = 2
	for k in 1500:
		await get_tree().physics_frame; t.throttle = 0.4 if t.speed() < 1.2 else 0.0; t.steer_in = haul.guide(0.0)
		if (m.global_transform.affine_inverse() * t.global_position).z < 3.7: break
	idle(); await secs(1.0); await snap.call("halfway", Vector3(-7.5, 1.6, 5.0), Vector3(0, 0.5, 2.2)); await climb(m, 0.0); haul.press(KEY_K); await secs(1.0); haul.swap(); haul._ramps(false); await secs(2.0); main.hud._left = 0.0
	await snap.call("strapped", Vector3(-6.5, 2.4, 5.0), Vector3(0, 0.5, 0.0)); await snap.call("strap_close", Vector3(-3.0, 1.2, -2.8), Vector3(-0.8, 0.5, -1.2)); await snap.call("top", Vector3(-3.5, 6.5, -1.0), Vector3(0, 0, -0.9)); await snap.call("player_loaded")
	on_trail(1, 60); await secs(2.0); await tow(1, 60, 72, 7.0); await secs(0.5); await snap.call("trail", Vector3(-8.0, 3.0, -6.0), Vector3(0, 0.6, -2.0))
	main.save.money = 5000; main.to_camp(); main.menu.show_garage(); await snap.call("garage"); main.menu.show_help(); await snap.call("help"); main.menu.back(); main.menu.back(); haul.put_away(); on_trail(1, 60); haul.pick("yj"); main.save.truck = "yj"; main.respawn_truck(false); await secs(2.0); on_trail(1, 60); await secs(2.0); await snap.call("yj_tows", Vector3(-7.0, 2.6, -7.5), Vector3(0, 0.3, -2.5)); await snap.call("yj_ball", Vector3(-1.9, 0.5, -3.7), Vector3(0, 0.1, -4.3)); get_tree().quit()
