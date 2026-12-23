class_name CrawlTest
extends Node
## Low range must hold the speed the pedal asks for, on the flat, uphill, downhill and over rocks: -- --crawl
var main
var bot: TestDriver
const SKY := 700.0

func ok(nm: String, good: bool, note := "") -> void: print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func wait(n: int) -> void:
	for k in n: await get_tree().physics_frame
## Drive for some seconds. Returns [average, slowest, fastest, most wheelspin, distance].
func go(speed: float, secs: float, back := false) -> Array:
	var t: Truck = main.truck; var lo := 99.0; var hi := 0.0; var sum := 0.0; var slip := 0.0; var a := t.global_position; var n := int(secs * 120)
	for k in n:
		t.crawl = speed; t.throttle = 0.0 if back or speed == 0.0 else 0.5; t.brake = 0.5 if back else 0.0; await get_tree().physics_frame
		if k > n / 3: var v := absf(t.speed()); lo = minf(lo, v); hi = maxf(hi, v); sum += v; for w in t.wheels: slip = maxf(slip, w.slip)
	return [sum / (n - n / 3 - 1), lo, hi, slip, t.global_position.distance_to(a)]
func say(r: Array) -> String: return "%.2f m/s, %.2f to %.2f, spin %.1f, %.1f m" % r
func slope(deg: float) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(40, 4, 300); c.shape = s; c.position.y = -2; b.add_child(c); b.rotation.x = deg_to_rad(deg); b.position.y = SKY; add_child(b); return b
func put(deg: float) -> void:
	var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.crawl = 0.0; t.mode = 2; var r := deg_to_rad(deg); t.place(Vector3(0, SKY + 0.95 / cos(r), 0), 0.0, Vector3(0, cos(r), sin(r))); await wait(150)

## How far sideways a slope may lean before a truck driving across it falls over, and the hardest turn at speed it stays up in.
func tippy() -> void:
	for id in Truck.TRUCKS:
		if bot.arg("truck") != "" and id != bot.arg("truck"): continue
		for up in [{}, {"engine": 3, "tires": 3, "lift": 3, "lockers": 1, "winch": 1, "armor": 2, "snorkel": 1, "lights": 1}]:
			main.save.truck = id; main.save.up[id] = up; main.respawn_truck(true); var t: Truck = main.truck; var held := 0; var roll := 0.0
			for deg in range(26, 58, 3):
				var b := StaticBody3D.new(); b.collision_layer = 1; var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(60, 4, 200); c.shape = x; c.position.y = -2; b.add_child(c); var pm := PhysicsMaterial.new(); pm.friction = 1.0; b.physics_material_override = pm; b.rotation.z = deg_to_rad(deg); b.position.y = SKY; add_child(b)
				t.mode = 1; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.place(Vector3(0, SKY + 0.95 / cos(deg_to_rad(deg)), 60), 0.0, b.global_basis.y); await wait(60); var over := false
				for k in 480: t.throttle = 0.35 if t.speed() < 3.0 else 0.0; t.steer_in = 0.25 * sin(k * 0.05); await get_tree().physics_frame; var lean := acos(clampf(t.global_basis.y.dot(b.global_basis.y), -1, 1)); over = over or lean > 0.9; roll = maxf(roll, lean if not over else 0.0)
				b.queue_free(); await wait(2)
				if over: break
				held = deg
			var f := slope(0.0); f.get_child(0).shape.size = Vector3(900, 4, 1200); t.place(Vector3(0, SKY + 0.95, 0), 0.0); await wait(60); t.mode = 1; t.locked = false; var most := 0.0; var fell := false
			for k in 1500:
				t.throttle = 1.0 if t.speed() < 14.0 else 0.0; t.steer_in = 0.0 if k < 700 else 1.0 if (k / 200) % 2 == 0 else -1.0; await get_tree().physics_frame; var l := acos(clampf(t.global_basis.y.y, -1, 1)); most = maxf(most, l); fell = fell or l > 1.0
				if id == "yj" and up.size() > 0 and k > 700 and k % 60 == 0 and bot.arg("truck") != "": print("  yj ", k, " v %.1f side %.1f lean %.2f yaw %.1f loads %s" % [t.speed(), t.linear_velocity.dot(t.global_basis.x), l, t.angular_velocity.y, t.wheels.map(func(w): return int(w.load))])
			f.queue_free(); await wait(2); t.damage = 0.0; print("TIPPY %-12s %-6s stays up on %d degrees sideways; hard swerve at 30 mph leans %d%s" % [id, "stock" if up.is_empty() else "full", held, rad_to_deg(most), " AND FALLS" if fell else ""])
			if bot.arg("crawl") == "tippy": continue
			ok("%s %s stands on side slopes and swerves" % [id, "stock" if up.is_empty() else "fully upgraded"], held >= 41 and not fell)
	main.save.up = {}

## Top speed in each range, 0 to 45 mph, and how often it changes gear on a long hill.
const FULL := {"engine": 3, "tires": 3, "lift": 3, "lockers": 1, "winch": 1, "armor": 2, "snorkel": 1, "lights": 1}
func gears() -> void:
	main.set_process(false)      # it would fetch us back from beyond the map
	for id in Truck.TRUCKS:
		for up in [{}, FULL]:
			main.save.truck = id; main.save.up[id] = up; main.truck.damage = 0.0; main.respawn_truck(true); var t: Truck = main.truck; t.damage = 0.0; var out := []; var nm := "%s %s" % [id, "stock" if up.is_empty() else "full"]
			for m in [2, 1]:
				var b := slope(0.0); b.get_child(0).shape.size.z = 9000.0; await put(0.0); t.mode = m; t.crawl = 0.0; var quick := 0.0; var best := 0.0
				for k in 120 * 45:
					t.throttle = 1.0; await get_tree().physics_frame; best = maxf(best, t.speed())
					if quick == 0.0 and t.speed() > 20.1: quick = k / 120.0
				b.queue_free(); await wait(3); out.append([best * 2.237, quick])
			var hills := []
			for deg in [8.0, 14.0, 20.0, 12.0]:
				var b := slope(deg); b.get_child(0).shape.size.z = 9000.0; await put(deg); t.mode = 1; t.crawl = 0.0; var was := t.gear; var n := 0; var v := 0.0
				for k in 120 * 25:
					t.throttle = 1.0 if deg != 12.0 else 0.75
					if deg == 12.0: t.apply_central_force(t.global_basis.z * t.mass * 1.6 * sin(k / 120.0 * 1.9))      # rough going: a hill that keeps changing
					await get_tree().physics_frame
					if t.gear != was: n += int(k > 960); was = t.gear
					if k > 960: v += t.speed() / 2040.0
				hills.append([n, v * 2.237]); b.queue_free(); await wait(3)
			print("GEARS %-18s low %d mph, high %d mph, 0 to 45 in %.1f s; hills of 8, 14, 20 degrees at %d, %d, %d mph with %d, %d, %d gear changes in 17 s, %d on a rough hill at %d mph" % [nm, out[0][0], out[1][0], out[1][1], hills[0][1], hills[1][1], hills[2][1], hills[0][0], hills[1][0], hills[2][0], hills[3][0], hills[3][1]])
			if bot.arg("crawl") == "gears0": continue
			ok(nm + " low range tops out at 25", absf(out[0][0] - 25.0) < 3.0); ok(nm + " high range gets to speed", out[1][0] > (72.0 if not up.is_empty() else 58.0)); ok(nm + " does not hunt for gears", hills.all(func(h): return h[0] <= 1) or hills[3][0] <= 4 and hills.slice(0, 3).all(func(h): return h[0] <= 1), str(hills))
	main.save.up = {}

func run() -> void:
	if bot.arg("crawl") == "trace":
		main.menu._go(); bot.active = true; main.jobs.quiet = true; main.settings.fuel = false; await wait(20); main.save.truck = "xj"; main.respawn_truck(true); var b0 := slope(24.0); await put(24.0); var t: Truck = main.truck
		for k in 720:
			t.crawl = 1.7; t.throttle = 0.5; await get_tree().physics_frame
			if k % 24 == 0: print("%d v %.2f gas %.2f gear %d rpm %d spins %s loads %s slip %.2f up %.2f x %.1f" % [k, t.speed(), t.crawl_gas, t.gear, t.rpm, t.wheels.map(func(w): return snappedf(w.spin * t.radius, 0.01)), t.wheels.map(func(w): return int(w.load)), t.wheels[2].slip, t.global_basis.y.y, t.global_position.x])
		get_tree().quit(); return
	if bot.arg("crawl") == "lever": main.menu._go(); bot.active = true; main.jobs.quiet = true; main.settings.fuel = false; await wait(20); await lever(); get_tree().quit(); return
	if bot.arg("crawl").begins_with("gears"): main.menu._go(); bot.active = true; main.jobs.quiet = true; main.settings.fuel = false; await wait(20); await gears(); get_tree().quit(); return
	main.menu._go(); bot.active = true; main.jobs.quiet = true; main.settings.fuel = false; await wait(20)
	if bot.arg("crawl") == "tippy": await tippy(); get_tree().quit(); return
	for id in Truck.TRUCKS:
		main.save.truck = id; main.respawn_truck(true); main.truck.damage = 0.0
		for deg in [0.0, 24.0, -24.0]:
			var b := slope(deg); await put(deg)
			for want in [Truck.CRAWL_SLOW, Truck.CRAWL_KEY]:
				var r := await go(want, 6.0); ok("%s holds %.1f at %d degrees" % [id, want, deg], absf(r[0] - want) < 0.22 + want * 0.12 and r[2] < want + 0.7 and r[3] < 1.2, say(r))
			var s := await go(0.0, 3.0); ok("%s stops and stays at %d degrees" % [id, deg], s[2] < 0.12, say(s)); b.queue_free(); await wait(3)
	main.save.truck = "xj"; main.respawn_truck(true); var b := slope(0.0); await put(0.0); var r := await go(1.0, 5.0, true); ok("backwards too", absf(r[0] - 1.0) < 0.3, say(r)); b.queue_free()
	ok("the trigger starts slow and ends quick", Truck.crawl_speed(0.1) < 0.45 and Truck.crawl_speed(0.5) < 1.6 and Truck.crawl_speed(0.92) > 3.3)
	await lever()
	main.save.truck = "xj"; main.save.up = {}; main.respawn_truck(true); main.set_process(false); var ice := slope(0.0); await put(0.0); var t: Truck = main.truck; t.steer_in = 0.6; var worst := 0.0      # one wheel in the air must not matter
	var step_ := StaticBody3D.new(); step_.collision_layer = 1; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.9, 0.7, 1.2); cs.shape = bx; step_.add_child(cs); step_.position = Vector3(-0.8, SKY, -4.0); add_child(step_)
	for k in 960:
		t.throttle = 0.5; t.crawl = 1.2; await get_tree().physics_frame; var lo := 1e9; var hi := -1e9
		for w in t.wheels: lo = minf(lo, w.spin); hi = maxf(hi, w.spin)
		worst = maxf(worst, (hi - lo) * t.radius) if k > 60 else 0.0
	ok("low range: all four wheels turn as one, turning and over a block", worst < 0.35, "%.2f m/s apart at most" % worst); t.steer_in = 0.0; ice.queue_free(); step_.queue_free(); main.set_process(true); await wait(3)
	if bot.arg("crawl") != "short": await tippy()
	print("CRAWL TEST DONE"); get_tree().quit()
## The manual gearbox: only the driver changes gear.
func lever() -> void:
	await wait(10); main.save.truck = "ridgeback"; main.respawn_truck(true); var t: Truck = main.truck; t.damage = 0.0; main.set_process(false); var b := slope(0.0); b.get_child(0).shape.size.z = 6000.0; await put(0.0); t.mode = 1; t.manual = true; var n := 0; var was := t.gear
	for k in 960:
		t.throttle = 1.0; await get_tree().physics_frame; n += int(t.gear != was); was = t.gear
		if k % 60 == 0 and bot.arg("crawl") in ["lever", "short"]: print("L ", k, " ", t.global_position, " v ", t.speed(), " up ", t.global_basis.y.y, " rpm ", t.rpm, " spin ", t.wheels[0].spin, " rev ", t.reverse)
	ok("manual: stays in first and stops at the redline", n == 0 and t.gear == 0 and t.speed() * 2.237 < 40.0 and t.speed() > 10.0, "%.0f mph" % (t.speed() * 2.237))
	var top := 0.0
	for g in 4:
		ok("manual: up to %d" % (g + 2), t.shift(1) and t.gear == g + 1)
		for k in 720: t.throttle = 1.0; await get_tree().physics_frame
		if bot.arg("crawl") == "lever": print("gear ", t.gear + 1, " ", t.global_position, " ", t.speed() * 2.237, " mph up ", t.global_basis.y.y, " rpm ", t.rpm)
		top = t.speed() * 2.237
	ok("manual: no sixth gear, and it gets to speed", not t.shift(1) and top > 55.0, "%.0f mph" % top); ok("manual: goes down one at a time, but not to first at top speed", t.shift(-1) and t.gear == 3 and t.shift(-1) and t.shift(-1) and t.gear == 1 and not t.shift(-1) and t.gear == 1, "gear %d" % (t.gear + 1)); t.manual = false; b.queue_free(); main.set_process(true)
	main.state = "play"; main.settings.manual = true; main.to_camp(); await wait(30); t.gear = 0; t.mode = 1
	var tap := func(btn: JoyButton, ms: float) -> void:
		for down in [true, false]:
			var e := InputEventJoypadButton.new(); e.button_index = btn; e.pressed = down; main._unhandled_input(e)
			if down: await get_tree().create_timer(ms / 1000.0, true, false, true).timeout; await get_tree().process_frame; await get_tree().process_frame
	await tap.call(JOY_BUTTON_RIGHT_SHOULDER, 60.0); ok("pad: a tap on the right bumper is a gear up", t.gear == 1 and t.mode == 1, "gear %d, range %d" % [t.gear + 1, t.mode]); await tap.call(JOY_BUTTON_RIGHT_SHOULDER, 600.0); ok("pad: holding it changes the range", t.mode == 2, "range %d" % t.mode); main.settings.manual = false
	await tap.call(JOY_BUTTON_RIGHT_SHOULDER, 30.0); ok("pad: automatic keeps the old bumpers", t.mode == 0)
