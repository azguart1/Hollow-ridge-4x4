class_name RocksTest
extends Node
## Checks for rocks and logs.
##   -- --rocks                   test lanes, alone
##   -- --logs2=host  and  -- --logs2=ADDRESS   two players and one log
##   -- --rockpics=FOLDER         pictures (needs a window)
##   -- --sweep                   a table of what each truck can climb, for tuning
const SKY := 400.0             # the lanes lie on a floor high above the map, so terrain and trees are out of the way
var main
var bot: TestDriver
var o: Obstacles
var fails := 0

func ok(nm: String, good: bool, note := "") -> void: fails += int(not good); print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
func wait(n: int) -> void:
	for k in n: await get_tree().physics_frame
func idle() -> void: var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false; t.winching = false
func begin() -> void:
	o = main.obstacles; main.menu._go(); bot.active = true; main.settings.fuel = false
	var b := StaticBody3D.new(); b.collision_layer = 1; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(200, 2, 200); c.shape = s; c.position.y = SKY - 1.0; b.add_child(c); add_child(b)
	var i := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = s.size; m.material = TruckModel.mat(Color(0.4, 0.34, 0.25), 1.0); i.mesh = m; i.position.y = SKY - 1.0; b.add_child(i)
func use(id: String, up: Dictionary) -> void: main.save.truck = id; main.save.up[id] = up; main.truck.damage = 0.0; main.respawn_truck(true); idle()
const BUILT := {"engine": 2, "tires": 2, "lift": 2, "lockers": 1, "winch": 1}
## One rock standing `high` out of the floor at x, z.
func rock(shape: int, x: float, z: float, high: float, wide: float, yaw := 0.0) -> StaticBody3D:
	var b := o._solid_body("rock", Vector3(x, SKY, z)); var size := Vector3(wide, high / 0.62 / _top(shape), wide); var c := CollisionShape3D.new(); c.shape = RockModel.all()[shape].solid; c.position.y = high - _top(shape) * size.y; c.rotation.y = yaw; c.scale = size; b.add_child(c)
	var i := MeshInstance3D.new(); i.mesh = RockModel.all()[shape].mesh; i.material_override = RockModel.mat(); i.scale = size; i.position = c.position; i.rotation.y = yaw; b.add_child(i); o.add_child(b); o.mark(b.position, wide + 3.0); return b
func _top(shape: int) -> float:
	var y := 0.0
	for p in RockModel.all()[shape].hull: y = maxf(y, p.y)
	return y
## A square stone step, twice as deep as it is high: the hardest shape there is.
func step(high: float) -> StaticBody3D:
	var b := o._solid_body("rock", Vector3(0, SKY, 0)); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(6, high, 3.0); c.shape = s; c.position.y = high * 0.5; b.add_child(c); o.add_child(b); o.mark(b.position, 6.0); return b
func wood(radius: float, z: float, sunk := 0.12) -> StaticBody3D:
	return o.add_fixed({"radius": radius, "length": 6.0, "taper": 1.0, "pos": [0, SKY + radius * (1.0 - sunk * 2.0), z], "rot": [0, sin(PI / 4), 0, cos(PI / 4)], "seed": 4})
## Drive forward over whatever is in the way. Returns [made it, seconds, highest speed upward, most it leaned, damage, lowest it got]
func climb(speed := 1.6, secs := 16.0, from := 5.0) -> Array:
	var t: Truck = main.truck; idle(); t.damage = 0.0; t.mode = 2; t.locked = t.level("lockers") > 0; t.place(Vector3(0, SKY + 0.9, from), 0.0); await wait(110); var time := 0.0; var up := 0.0; var lean := 1.0; var low := 1e9
	while time < secs and t.global_position.z > -5.5:
		var v := t.speed(); t.throttle = clampf((speed - v) * 0.9 + 0.18, 0.0, 1.0) if v < speed else 0.0; t.brake = 0.0; t.steer_in = clampf(atan2(t.global_position.x, 6.0) * 2.0 - t.global_basis.z.x * -2.0, -1, 1) * 0.0
		await get_tree().physics_frame; time += 1.0 / 120.0; up = maxf(up, t.linear_velocity.y); lean = minf(lean, t.global_basis.y.y); low = minf(low, t.global_position.y - SKY)
	idle(); return [t.global_position.z <= -5.5, time, up, lean, t.damage, low]
## A loose log lying across the lane.
func loose(type: String, z: float) -> DownedLog:
	var h: float = o.types.logs[type].radius; var l := o._add(5000 + randi() % 1000, type, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, SKY + h * 0.97, z))); l.extra = true; return l
func solo() -> void:
	await wait(5); begin(); solidtest(); var t: Truck; var only: String = bot.arg("only")
	if only == "" or only == "lanes": await lanes()
	if only == "" or only == "loose": await rolling()
	if only == "" or only == "winch": await winching()
	if only == "" or only == "calm": await calm()
	if only == "" or only == "hits": await hits()
	if only == "" or only == "map": await onmap()
	if only == "" or only == "cost": await cost()
	print("RESULT rocks ", "all good" if fails == 0 else "%d FAILED" % fails); get_tree().quit()
func lanes() -> void:
	for id in Truck.TRUCKS:
		for up in [{}, BUILT]:
			use(id, up); var big: bool = up.size() > 0; var bad := []; var top := 0.0; var hurt := 0.0; var low := 1e9
			for q in [["rock", 0.45], ["ledge", 0.35], ["step", 0.4], ["log", 0.44]] if not big else [["rock", 0.7], ["ledge", 0.6], ["step", 0.6], ["log", 0.6]]:
				var b := rock(4, -0.8, 0, q[1], 0.75) if q[0] == "rock" else rock(4, 0, 0, q[1], 2.6) if q[0] == "ledge" else step(q[1]) if q[0] == "step" else wood(q[1] * 0.5 / 0.88, 0)
				var r: Array = await climb(); b.queue_free(); top = maxf(top, r[2]); hurt = maxf(hurt, r[4]); low = minf(low, r[5])
				if not r[0]: bad.append("%s %.2f" % q)
			ok("%s %s climbs what it should" % [id, "built" if big else "stock"], bad.is_empty(), "failed: %s" % [bad] if bad.size() else "top speed upward %.1f m/s" % top); ok("%s %s: creeping never hurts, never pops up, never falls through" % [id, "built" if big else "stock"], hurt == 0.0 and top < 2.6 and low > 0.1, "damage %.3f, lowest %.2f m" % [hurt, low])
			if not big: var b := step(1.15); var r: Array = await climb(1.6, 9.0); b.queue_free(); ok("%s stock cannot climb a 1.15 m wall" % id, not r[0] and r[4] == 0.0)
func rolling() -> void:
	for id in Truck.TRUCKS:
		use(id, {})
		for type in ["pole", "mid", "heavy"]:
			var l := loose(type, 0.0); var r: Array = await climb(2.0, 20.0); var moved := l.global_position.distance_to(l.home.origin); var h := l.global_position.y - SKY; await wait(300)
			ok("%s drives over a loose %s log" % [id, type], r[0] and r[2] < 2.0 and r[4] == 0.0 and moved < 14.0 and h < 1.0, "%.1f s, up %.1f m/s, log %.0f kg moved %.1f m, resting %s" % [r[1], r[2], l.mass, moved, not l.ours]); o.drop(l.id)
func winching() -> void:
	use("yj", {"winch": 1}); var t: Truck = main.truck; var l := loose("heavy", -14.0); t.place(Vector3(0, SKY + 0.9, 0), 0.0); await wait(120); o._near.append(l); var hooked := o.hook(t); var p := t.global_position; t.winching = true; await wait(1500); t.winching = false
	ok("winch reels a log in while the brakes hold", hooked and o.rope.get("reel", false) and l.nearest(t.global_position).distance_to(t.global_position) < 5.0 and t.global_position.distance_to(p) < 0.6, "log at %.1f m, truck slid %.2f m" % [l.nearest(t.global_position).distance_to(t.global_position), t.global_position.distance_to(p)]); t.winch_on = false; await wait(5); ok("letting go drops the rope", not o.roped() and not t.roped); o.drop(l.id)
	use("ridgeback", {}); t = main.truck; l = loose("heavy", 6.0); t.place(Vector3(0, SKY + 0.9, 0), 0.0); await wait(120); hooked = o.hook(t); t.throttle = 0.5; await wait(600); t.throttle = 0.0; ok("a strap drags a log without a winch", hooked and l.global_position.z < 0.0, "log moved %.1f m, pull %.0f N" % [6.0 - l.global_position.z, o.rope.get("pull", 0.0)]); t.winch_on = false; await wait(10); o.drop(l.id)
	# a real trail, blocked, then cleared. This is what an objective would do
	var got := []; o.log_cleared.connect(func(id: int): got.append(id)); var r := RandomNumberGenerator.new(); r.seed = 3; var id := o.log_across(1, 60, r, "mid"); ok("log_across blocks a trail", id > 0 and not o.log_clear(id)); l = o.logs[id]
	var a: Vector3 = main.pt(1, 60); var d: Vector3 = (main.pt(1, 62) - main.pt(1, 58)).normalized(); var from := a + d.cross(Vector3.UP) * 1.0 + d * 5.5; use("ridgeback", {}); t = main.truck; t.place(Vector3(from.x, main.world.height(from.x, from.z) + 1.0, from.z), atan2(-d.x, -d.z)); await wait(120); hooked = o.hook(t); t.mode = 1; t.throttle = 0.5; t.steer_in = 0.0; var n := 0
	while n < 1600 and not o.log_clear(id): t.throttle = 0.45 if t.speed() < 3.0 else 0.0; t.steer_in = -0.55 if n > 200 else 0.0; await get_tree().physics_frame; n += 1
	idle(); await wait(150); ok("dragging it off clears the trail and says so", hooked and o.log_clear(id) and got.has(id), "%.1f s, now %.1f m from the middle" % [n / 120.0, Vector2(o.log_at(id).x - a.x, o.log_at(id).z - a.z).length()]); o.remove_log(id); ok("objective logs can be taken away", not o.logs.has(id))
	var ids := []; var had: int = o.logs.values().filter(func(l): return l.extra).size()      # an objective may have one out already
	for k in 12: ids.append(o.log_across(0, 80 + k * 5))
	ok("one player cannot fill the map with logs", ids.filter(func(x): return x > 0).size() + had == Obstacles.MOST_EXTRA); for x in ids: o.remove_log(x)
func calm() -> void:
	for id in (["ridgeback", "oldmule"] if bot.arg("many") == "" else ["oldmule", "oldmule", "oldmule", "oldmule", "yj"]):
		use(id, {}); var t: Truck = main.truck; var pile := []
		for k in 5: var l := loose(["mid", "small", "pole", "mid", "heavy"][k], -1.9 + k * 0.95); pile.append(l)
		var top := loose("small", 0.4); top.home.origin.y += 0.42; top.rest(top.home); pile.append(top); t.place(Vector3(0, SKY + 1.7, 0), 0.0); await wait(20); for l in pile: o._claim_it(l)
		await wait(1200); var p := t.global_position; var worst := 0.0; var fast := 0.0; var last := 0
		for k in 7200:
			await get_tree().physics_frame; if t.linear_velocity.length() > 0.05: last = k
			worst = maxf(worst, t.linear_velocity.length())
			for l: DownedLog in pile: if l.ours: fast = maxf(fast, l.linear_velocity.length())
		ok("%s parked on a log pile for 60 s stays calm" % id, worst < 0.12 and t.global_position.distance_to(p) < 0.08 and t.damage < 0.02, "truck moved %.3f m, fastest %.3f m/s, logs %.3f m/s, %d still awake, last moved after %.1f s" % [t.global_position.distance_to(p), worst, fast, pile.filter(func(l): return l.ours).size(), last / 120.0]); for l in pile: o.drop(l.id)
func hits() -> void:
	for q in [[1.8, 0.0, 0.0], [7.0, 0.01, 0.2], [13.0, 0.04, 0.36]]:
		use("ridgeback", {}); var t: Truck = main.truck; var b := rock(1, 0.0, -4.0, 1.5, 2.4); t.place(Vector3(0, SKY + 0.9, 4.0), 0.0); await wait(130); t.linear_velocity = Vector3(0, 0, -q[0]); t.last_vel = t.linear_velocity
		for w in t.wheels: w.spin = q[0] / t.radius
		for k in 420: t.throttle = 0.3 if q[0] < 2.0 and t.speed() < q[0] else 0.0; await get_tree().physics_frame
		ok("hitting a boulder at %.0f mph" % (q[0] * 2.237), t.damage >= q[1] and t.damage <= q[2], "damage %.0f%%" % (t.damage * 100)); b.queue_free()
func onmap() -> void:
	for p in o.places.filter(func(x): return x.has("top")):
		use("ridgeback", {}); var t: Truck = main.truck; var a := Vector3(p.easy[0], 0, p.easy[1]); var top := Vector3(p.top[0], p.top[1], p.top[2]); a.y = main.world.height(a.x, a.z) + 1.0; t.mode = 2; t.place(a, atan2(a.x - top.x, a.z - top.z), main.world.normal(a.x, a.z)); await wait(120); var n := 0
		while n < 2400 and Vector2(t.global_position.x - top.x, t.global_position.z - top.z).length() > 1.5: var g := t.global_transform.affine_inverse() * top; t.steer_in = clampf(atan2(-g.x, -g.z) * 2.0, -1, 1); t.throttle = 0.55 if t.speed() < 2.2 else 0.0; await get_tree().physics_frame; n += 1
		idle(); await wait(120); ok("a stock truck reaches the flat top of %s by the easy way" % p.name, t.global_position.y > top.y and t.damage < 0.01 and t.global_basis.y.y > 0.95, "%.0f s, damage %.2f" % [n / 120.0, t.damage])
	o.data.loose = []; o.logs.keys().map(func(id): if id >= Obstacles.LOOSE and id < Obstacles.LOOSE + 1000: o.drop(id)); main.to_camp(); await wait(30); var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state; o.scatter_logs(5); var was := {}; var gap := 0.0
	for l: DownedLog in o.logs.values().filter(func(l): return l.id < Obstacles.LOOSE or l.id >= Obstacles.LOOSE + 1000):      # not the loose tires of the pits
		was[l.id] = l.global_transform
		for z in [-0.8, 0.0, 0.8]: var p := l.global_transform * Vector3(0, 0, z * l.half); gap = maxf(gap, p.y - main.world.height(p.x, p.z) - l.radius)
	o.scatter_logs(6); var other := o.logs.values().filter(func(l): return not was.has(l.id) or was[l.id].origin.distance_to(l.global_position) > 0.2).size(); o.scatter_logs(5); ok("the same number gives the same logs, another number gives others", was.size() > 10 and o.logs.size() == was.size() and o.logs.values().all(func(l): return was[l.id].is_equal_approx(l.global_transform)) and other > 5, "%d logs, %d differ" % [was.size(), other])
	ok("loose logs lie on the ground", gap < 0.4, "biggest gap under one %.2f m" % gap); await wait(60); ok("nothing is awake when nobody is near", o.logs.values().all(func(l): return not l.ours))
	for l in o.logs.values(): o._claim_it(l)      # shake them all loose at once, also the ones on hills
	await wait(2400); var far := 0.0; var awake := 0; var fell := 0
	for l: DownedLog in o.logs.values(): far = maxf(far, l.global_position.distance_to(was[l.id].origin)); awake += int(l.ours); fell += int(l.global_position.y < main.world.height(l.global_position.x, l.global_position.z) - 0.1)
	ok("logs set free on hills come to rest", awake == 0 and fell == 0, "furthest rolled %.1f m, %d awake" % [far, awake])
	ok("bad positions from others are refused", not Obstacles.good_pose(PackedFloat32Array([NAN, 0, 0, 0, 0, 0, 1])) and not Obstacles.good_pose(PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])) and not Obstacles.good_pose(PackedFloat32Array([5000, 0, 0, 0, 0, 0, 1])) and Obstacles.good_pose(PackedFloat32Array([5, 20, 5, 0, 0, 0, 1])))
func cost() -> void:
	use("ridgeback", {}); var t: Truck = main.truck; var g: Dictionary = o.gardens.filter(func(x): return x.trail == 3)[0]; var a := along(3, (g.start + g.end) * 0.5); var out := []
	for p: Vector3 in [Vector3(30, main.world.height(30, -100), -100), a[0]]:
		t.place(p + Vector3.UP, 0.0); await wait(120); var t0 := Time.get_ticks_usec()
		for k in 500: t._springs(1.0 / 120.0, t.global_basis)
		out.append((Time.get_ticks_usec() - t0) / 500.0); t.place(p + Vector3.UP, 0.0); await wait(5)
	var t1 := Time.get_ticks_usec(); for k in 500: o._physics_process(0.00001)
	print("INFO cost of the wheels each step: %.0f us on open ground, %.0f us among rocks. Loose logs and messages: %.0f us" % [out[0], out[1], (Time.get_ticks_usec() - t1) / 500.0])
func sweep() -> void:
	await wait(5); begin(); solidtest(); var kinds := [["ridgeback", {}], ["ridgeback", BUILT], ["yj", {}], ["yj", BUILT], ["oldmule", {}]]
	if bot.arg("only") != "": kinds = [kinds[int(bot.arg("only"))]]
	for k in kinds:
		use(k[0], k[1]); print("INFO ", k[0], " ", "built" if k[1].size() else "stock", " R ", main.truck.radius)
		for what in (["one rock", "ledge", "step", "log"] if bot.arg("sweep") == "1" else [bot.arg("sweep")]):
			var line := ""
			for h in [0.3, 0.4, 0.5, 0.6, 0.7, 0.85, 1.0]:
				var b: Array = [rock(4, 0.0 if what == "ledge" else -0.8, 0, h, 2.6 if what == "ledge" else 0.75)] if what in ["one rock", "ledge"] else [step(h)] if what == "step" else [wood(h * 0.5 / 0.88, 0)]
				var r: Array = await climb(); line += "  %.2f:%s %.1fs up%.1f lean%.2f d%.2f" % [h, "yes" if r[0] else "NO ", r[1], r[2], r[3], r[4]]
				for x in b: x.queue_free()
			print("INFO   %-9s" % what, line)
	get_tree().quit()

## Pictures: a list of [name, truck, place, facing, where the camera is seen from the truck, look higher, hour]
func shot(dir: String, nm: String, from: Vector3, at: Vector3, fov := 50.0) -> void:
	var c: Camera3D = main.cam; main.set_process(false); c.fov = fov; from.y = maxf(from.y, main.world.height(from.x, from.z) + 0.5 if from.y < SKY - 20.0 else from.y); c.global_position = from; c.look_at(at)
	RenderingServer.render_loop_enabled = true; for k in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); print("shot ", nm); RenderingServer.render_loop_enabled = false      # drawing is slow in tests: only draw the pictures
func along(t: int, s: float) -> Array:      # [place, direction] at s metres along a trail
	var pts: Array = main.world.data.trails[t].pts; var left := s
	for i in pts.size() - 1:
		var a: Vector3 = main.pt(t, i); var b: Vector3 = main.pt(t, i + 1); var n := Vector2(b.x - a.x, b.z - a.z).length()
		if left <= n: return [a.lerp(b, left / n), (b - a).normalized()]
		left -= n
	return [main.pt(t, 0), Vector3.FORWARD]
## --pic=name,name takes only those
func _asked(want: String, nm: String, usual: bool) -> bool: return usual if want == "" else nm in want.split(",")
func pictures(dir: String) -> void:
	RenderingServer.render_loop_enabled = false
	await wait(5); o = main.obstacles; main.menu._go(); main.hud.modulate.a = 0.0; main.hud._left = 0.0; main.hour = 10.5; bot.active = true; var want: String = bot.arg("pic"); var seen := {}
	for g in o.gardens:
		var nm := "garden_%d_%d" % [g.trail, seen.get(g.trail, 0)]; seen[g.trail] = seen.get(g.trail, 0) + 1
		if not _asked(want, nm, seen[g.trail] < 2): continue
		var a := along(int(g.trail), g.start - 7.0); var m := along(int(g.trail), (g.start + g.end) * 0.5); main.truck.place(a[0] + Vector3.UP * 1.1, atan2(-a[1].x, -a[1].z)); await wait(60); main._daylight(); var side: Vector3 = m[1].cross(Vector3.UP)
		await shot(dir, nm, m[0] - m[1] * 13.0 + side * 6.5 + Vector3.UP * 5.0, m[0]); await shot(dir, nm + "_low", m[0] + m[1] * 7.5 - side * 1.5 + Vector3.UP * 1.5, m[0] - m[1] * 4.0)
	for p in o.places:
		var nm: String = "place_" + str(p.name).to_snake_case().replace(" ", "_").replace("'", "")
		if not _asked(want, nm, true): continue
		var c := Vector3(p.pos[0], p.pos[1], p.pos[2]); var s := Vector3(p.sign[0], c.y, p.sign[1]); var d := (s - c).normalized(); main.truck.place(Vector3(s.x + d.z * 5, main.world.height(s.x + d.z * 5, s.z - d.x * 5) + 1.2, s.z - d.x * 5), atan2(d.x, d.z)); await wait(60); main._daylight()
		await shot(dir, nm, c + d * 27.0 + Vector3(-d.z, 0, d.x) * 8.0 + Vector3.UP * 11.0, c, 58.0); await shot(dir, nm + "_b", c - Vector3(-d.z, 0, d.x) * 19.0 + Vector3.UP * 5.0, c + Vector3.UP, 58.0)
	if (want == "" or "flex" in want) or _asked(want, "flex_yj", false):      # a truck creeping through the hard side
		var g: Dictionary = o.gardens.filter(func(x): return x.trail == 5)[0]; var yj := _asked(want, "flex_yj", false); use("yj" if yj else "ridgeback", {"lift": 2, "tires": 2, "winch": 1} if yj else {}); main.truck.mode = 2
		var a := along(5, g.start + 1.0); var m := along(5, g.end); var side: Vector3 = a[1].cross(Vector3.UP) * -g.easy * 1.5; var p: Vector3 = a[0] + side; main.truck.place(p + Vector3.UP * 1.3, atan2(-a[1].x, -a[1].z)); await wait(60); var best := 0.0; var n := 0
		while n < 900:      # stop where the axles are crossed the most
			var to: Vector3 = main.truck.global_transform.affine_inverse() * ((m[0] as Vector3) + side); main.truck.steer_in = clampf(atan2(-to.x, -to.z) * 2.0, -1, 1); main.truck.throttle = 0.5 if main.truck.speed() < 1.2 else 0.0; await get_tree().physics_frame; n += 1
			var w: Array = main.truck.wheels; best = absf((w[0].length - w[1].length) - (w[2].length - w[3].length))
			if n > 200 and best > 0.42: break
		idle(); await wait(8); main._daylight(); var tp: Vector3 = main.truck.global_position; var f: Vector3 = -main.truck.global_basis.z; var r: Vector3 = main.truck.global_basis.x; print("INFO flex ", best)
		await shot(dir, "flex_yj" if yj else "flex", tp + f * 5.0 + r * 3.6 + Vector3.UP * 0.7, tp + Vector3.UP * 0.2, 48.0)
	for q in [["cross", 3], ["cross4", 5]]:      # climbing a fixed log
		if not _asked(want, q[0], q[0] == "cross"): continue
		use("ridgeback", {}); var pts: Array = main.world.data.trails[q[1]].pts; var l: Dictionary = {}
		for x in o.data.fixed:
			if x.has("notch") and l.is_empty() and pts.any(func(p): return Vector2(p[0] - x.pos[0], p[2] - x.pos[2]).length() < 1.7): l = x
		var c := Vector3(l.pos[0], l.pos[1], l.pos[2]); var z := Basis(Quaternion(l.rot[0], l.rot[1], l.rot[2], l.rot[3])).z; var x := z.cross(Vector3.UP).normalized(); var s := c - x * 5.0 - z * 0.4; main.truck.mode = 2; main.truck.place(Vector3(s.x, main.world.height(s.x, s.z) + 1.0, s.z), atan2(-x.x, -x.z)); await wait(60); var n := 0
		while n < 900 and (main.truck.global_position - c).dot(x) < -1.05: main.truck.throttle = 0.45 if main.truck.speed() < 1.2 else 0.0; await get_tree().physics_frame; n += 1
		idle(); await wait(6); main._daylight(); await shot(dir, q[0], c - x * 0.5 + z * 5.2 + x * 3.4 + Vector3.UP * 1.3, c - x * 0.8 + Vector3.UP * 0.4, 48.0)
	if _asked(want, "winched", true):      # dragging a log off a trail
		var id := o.log_across(3, 70, null, "mid"); var l: DownedLog = o.logs[id]; var a: Vector3 = main.pt(3, 70); var d: Vector3 = (main.pt(3, 72) - main.pt(3, 68)).normalized(); use("yj", {"winch": 1, "lift": 1}); var s := a - d * 11.0 + d.cross(Vector3.UP) * 1.5; main.truck.place(Vector3(s.x, main.world.height(s.x, s.z) + 1.0, s.z), atan2(-d.x, -d.z)); await wait(120); o.hook(main.truck); main.truck.winching = true; await wait(420); main._daylight(); main._cable()
		var tp: Vector3 = main.truck.global_position; await shot(dir, "winched", tp + d.cross(Vector3.UP) * 6.0 + d * 1.0 + Vector3.UP * 2.4, tp.lerp(l.global_position, 0.6), 60.0)
	var i := 0
	for l in o.data.fixed:
		i += 1; var nm := "log_%d" % i
		if not _asked(want, nm, i in [2, 25, 70]): continue
		var c := Vector3(l.pos[0], l.pos[1], l.pos[2]); var z := Basis(Quaternion(l.rot[0], l.rot[1], l.rot[2], l.rot[3])).z; var x := z.cross(Vector3.UP).normalized(); main.truck.place(Vector3(c.x + 30, main.world.height(c.x + 30, c.z) + 1.0, c.z), 0.0); await wait(30); main._daylight()
		await shot(dir, nm, c + x * 5.0 - z * 4.0 + Vector3.UP * 2.6, c)
	get_tree().quit()

## Rays dropped on every rock: does the solid shape match what is drawn, and is every rock standing in the ground?
func solidtest() -> void:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state; var worst := 0.0; var n := 0; var sunk := 0; var hung := -9.0; var shapes := RockModel.all()
	for r in o.data.rocks:
		var at := Transform3D(Basis(Quaternion(r[4], r[5], r[6], r[7])), Vector3(r[1], r[2], r[3])) * Transform3D(Basis.from_scale(Vector3(r[8], r[9], r[10]))); var top := Vector3(0, -1e9, 0); var low := 1e9
		for p in shapes[int(r[0])].hull: var q: Vector3 = at * p; low = minf(low, q.y - main.world.height(q.x, q.z)); if q.y > top.y: top = q
		if top.y < main.world.height(top.x, top.z) + 0.02: sunk += 1; continue
		var q := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.3 - (top - at.origin).slide(Vector3.UP) * 0.03, top - Vector3.UP * 1.0, 1); var h := space.intersect_ray(q); n += 1; hung = maxf(hung, low)
		if h and h.collider.get_meta("kind", "") == "rock" and h.position.y < top.y + 0.02: worst = maxf(worst, top.y - h.position.y)
	ok("rocks are solid where they are drawn", worst < 0.15, "%d rocks, worst %.3f m, %d hidden in the ground" % [n, worst, sunk]); ok("no rock hangs in the air", hung < 0.0, "highest underside %.2f m" % hung)

## Two players and the same logs: -- --logs2=host --port=7831   and   -- --logs2=127.0.0.1:7831 --port=7831
func duo() -> void:
	var is_host: bool = bot.arg("logs2") == "host"; var net: Net = main.net; o = main.obstacles; main.settings.name = "Sam" if is_host else "Ben"; var tell := func(nm: String, good: bool, note := "") -> void: ok(("Host: " if is_host else "Ben: ") + nm, good, note)
	var pause := func(s: float) -> void: await get_tree().create_timer(s).timeout
	var meet := func(n: int) -> bool: net._test_step.rpc(n); return await bot.until(func(): return net.test_step >= n, 60.0)
	var tell_spot := func(l: DownedLog) -> void: net._test_spot.rpc(l.global_position, l.global_transform * Vector3(0, 0, l.half))
	var same := func(l: DownedLog, nm: String) -> void:      # the other side tells where it sees the log
		var good: bool = await bot.until(func(): return net.has_meta("spot"), 30.0); await pause.call(0.5); var s: Array = net.get_meta("spot", [Vector3.ZERO, Vector3.ZERO]); net.remove_meta("spot"); var far := maxf(s[0].distance_to(l.global_position), s[1].distance_to(l.global_transform * Vector3(0, 0, l.half))); tell.call(nm, good and far < 0.03, "%.1f cm apart" % (far * 100))
	var wind := func(l: DownedLog) -> void:      # park near it and winch it a few metres
		var p := l.global_position; var side := l.global_basis.z.cross(Vector3.UP).normalized(); var at := p + side * 11.0; main.save.truck = "yj"; main.save.up = {"yj": {"winch": 1, "tires": 1}}; main.respawn_truck(true); main.truck.place(Vector3(at.x, main.world.height(at.x, at.z) + 1.0, at.z), atan2(side.x, side.z), main.world.normal(at.x, at.z)); await pause.call(2.0)
		var got := o.hook(main.truck); tell.call("hooks the log", got and o.rope.log == l); main.truck.winching = true; await pause.call(5.0); main.truck.winching = false; main.truck.winch_on = false
	main.jobs.quiet = true; main.jobs.wipe()      # objectives put out logs of their own
	bot.active = true; main.settings.fuel = false; main.menu.show_together(); await pause.call(0.3)
	if is_host: main.menu._host()
	else: net.join(bot.arg("logs2"))
	tell.call("connects", await bot.until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 90.0)); bot.active = true
	if not net.on: get_tree().quit(); return
	await pause.call(2.0); var ids := o.logs.keys(); ids.sort(); var l: DownedLog = o.logs[ids[3]]; tell.call("has the logs", ids.size() > 10, "%d logs, set %d" % [ids.size(), o.round_]); await meet.call(1)
	if is_host: tell_spot.call(l)
	else: await same.call(l, "starts with the same logs as the host")
	await meet.call(2); var was := l.global_position; var seen := [0.0]
	if is_host: await wind.call(l); await bot.until(func(): return not l.ours, 20.0); tell.call("log comes to rest", l.owner_id == 0, "moved %.1f m" % was.distance_to(l.global_position)); await pause.call(1.0); tell_spot.call(l)
	else:
		tell.call("sees who moves it", await bot.until(func(): return l.owner_id == 1, 20.0)); tell.call("sees it move while it is being winched", await bot.until(func(): return l.owner_id == 1 and was.distance_to(l.global_position) > 0.8, 12.0)); await same.call(l, "it lies in the same place for both after the host moved it"); tell.call("and it did move", was.distance_to(l.global_position) > 1.0, "%.1f m" % was.distance_to(l.global_position))
	await meet.call(3); main.to_camp(); l = o.logs[ids[5]]; was = l.global_position; await meet.call(4)
	if not is_host: await wind.call(l); await bot.until(func(): return not l.ours, 20.0); await pause.call(1.0); tell_spot.call(l)
	else: await same.call(l, "it lies in the same place for both after a friend moved it"); tell.call("and it did move", was.distance_to(l.global_position) > 1.0, "%.1f m" % was.distance_to(l.global_position))
	await meet.call(5)
	if not is_host: net.set_meta("mine", o.log_across(1, 60)); var x: DownedLog = o.logs[net.get_meta("mine")]; tell_spot.call(x)
	else: await bot.until(func(): return o.logs.values().any(func(q): return q.extra), 10.0); var x: Array = o.logs.values().filter(func(q): return q.extra); tell.call("sees a log an objective put down", x.size() == 1 and not o.log_clear(x[0].id)); if x.size(): await same.call(x[0], "in the same place")
	await meet.call(6)
	if not is_host: o.remove_log(net.get_meta("mine"))
	else: tell.call("and sees it taken away", await bot.until(func(): return o.logs.values().all(func(q): return not q.extra), 10.0))
	await meet.call(7); l = o.logs[ids[5]]      # leave and come back: a late friend must get moved logs, not fresh ones
	if not is_host:
		net.leave(); await pause.call(2.0); o.scatter_logs(77); net.test_step = 0; net.join(bot.arg("logs2")); await bot.until(func(): return net.on and net.ghosts.size() == 1, 60.0); await pause.call(2.5); net._test_step.rpc(8); await same.call(o.logs[ids[5]], "a friend who joins late gets the moved logs"); l = o.logs[ids[7]]; await wind.call(l); await pause.call(0.0); main.truck.winch_on = true; print("Ben: quits while its log may still move"); net.leave(); get_tree().quit(); return
	await bot.until(func(): return net.test_step >= 8, 60.0); await pause.call(0.5); tell_spot.call(l); var k: DownedLog = o.logs[ids[7]]; await bot.until(func(): return k.owner_id > 1, 60.0); tell.call("a friend moves another log", k.owner_id > 1); await bot.until(func(): return net.players.size() == 1, 40.0); tell.call("the log rests after its mover left", await bot.until(func(): return k.owner_id == 0, 25.0)); var before := k.global_position
	net.run.state = "gather"; await pause.call(1.0); net.run.state = ""; tell.call("a group trail run brings a fresh set", o.logs.size() > 5 and (not o.logs.has(ids[7]) or o.logs[ids[7]].global_position.distance_to(before) > 0.3), "set %d" % o.round_); print("RESULT logs2 ", "all good" if fails == 0 else "%d FAILED" % fails); get_tree().quit()
