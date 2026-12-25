class_name TestDriver
extends Node
## Drives trails by itself for testing: godot --path . -- --trail=5 --upg
var main
var active := false
var tr := -1
var i := 0
var clock := 0.0
var stuck := 0.0
var last := Vector3.ZERO
var shots := []
var n := 0
var t0 := 0.0
var helps := 0
var log_ := []
## --real keeps the pace of a real clock even when the engine runs with --fixed-fps, so two copies can play together.
var _real := option("real") != ""
var _beat := 0
func _process(_dt: float) -> void:
	if not _real: return
	var now_ := Time.get_ticks_usec(); if _beat == 0 or now_ > _beat + 50000: _beat = now_
	if now_ < _beat: OS.delay_usec(_beat - now_)
	_beat += 16667
## Any test for two players also takes =both, like --haul2=both --real: both copies of the game run in one program. It ends when the first of them is done.
var _two := QaTest.second
func arg(k: String) -> String: var v := option(k); return v if v != "both" or k == "qa2" else "127.0.0.1:%d" % Net.PORT if _two else "host"
static func option(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.get_slice("=", 0) == "--" + k: return a.get_slice("=", 1) if "=" in a else "1"
	return ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.ends_with("=both") and not _two and arg("qa2") == "": QaTest.second_game.call_deferred(main)
	if arg("look") != "": look.call_deferred(arg("look")); set_physics_process(false)
	if arg("trucks") != "": trucktest.call_deferred(); set_physics_process(false)
	if arg("self") != "": selftest.call_deferred(); set_physics_process(false)
	if arg("update") != "": updatetest.call_deferred(); set_physics_process(false)
	if arg("guard") != "": var gt := GuardTest.new(); gt.main = main; gt.bot = self; add_child(gt); set_physics_process(false); gt.run.call_deferred(arg("guard"))      # what other people's games and files may do to us
	if arg("fix") != "": fixtest.call_deferred(); set_physics_process(false)
	if arg("crew") != "": crewtest.call_deferred(); set_physics_process(false)
	if arg("edge") != "": edgetest.call_deferred(); set_physics_process(false)
	if arg("net") != "": nettest.call_deferred(); set_physics_process(false)
	if arg("saves") != "": savetest.call_deferred(arg("saves")); set_physics_process(false)
	if arg("pad") != "": padtest.call_deferred(arg("pad")); set_physics_process(false)
	if arg("shots") != "": shoot.call_deferred(arg("shots")); set_physics_process(false)
	if arg("haul") + arg("haul2") + arg("haulpics") + arg("seat2") != "":      # the trailer has its own test file
		var h := HaulTest.new(); h.main = main; h.bot = self; add_child(h); set_physics_process(false)
		if arg("haul") != "": h.solo.call_deferred()
		elif arg("seat2") != "": h.seat_duo.call_deferred()
		elif arg("haulpics") != "": h.pictures.call_deferred(arg("haulpics"))
		else: h.duo.call_deferred()
	if arg("rocks") != "" or arg("logs2") != "" or arg("rockpics") != "" or arg("sweep") != "":      # rocks and logs have their own test file
		var r := RocksTest.new(); r.main = main; r.bot = self; add_child(r); set_physics_process(false)
		if arg("rocks") != "": r.solo.call_deferred()
		elif arg("sweep") != "": r.sweep.call_deferred()
		elif arg("rockpics") != "": r.pictures.call_deferred(arg("rockpics"))
		else: r.duo.call_deferred()
	if arg("stones") + arg("stonepics") != "":      # the new rocks and logs
		var st := StoneTest.new(); st.main = main; st.bot = self; add_child(st); set_physics_process(false); st.run.call_deferred()
	if arg("jobs") + arg("jobs2") + arg("jobspots") + arg("jobpics") != "":      # objectives and money have their own test file
		var j := JobsTest.new(); j.main = main; j.bot = self; add_child(j); set_physics_process(false)
		if arg("jobspots") != "": j.spots.call_deferred()
		elif arg("jobs") != "": j.solo.call_deferred()
		elif arg("jobpics") != "": j.pictures.call_deferred(arg("jobpics"))
		else: j.duo.call_deferred()
	if arg("side") + arg("sidepics") + arg("film") != "":      # side trails
		var sd := SideTest.new(); sd.main = main; sd.bot = self; add_child(sd); set_physics_process(false)
		if arg("side") != "": sd.solo.call_deferred()
		elif arg("film") != "": sd.film.call_deferred()
		else: sd.pictures.call_deferred(arg("sidepics"))
	if arg("signs") + arg("signpics") != "":      # tags, posts, boards and the trail guide
		var sg := SignsTest.new(); sg.main = main; sg.bot = self; add_child(sg); set_physics_process(false)
		if arg("signs") != "": sg.solo.call_deferred()
		else: sg.pictures.call_deferred(arg("signpics"))
	if arg("mapedit") + arg("mapeditpics") + arg("mapnet") != "":      # the map editor and map packs
		var me := MapEditTest.new(); me.main = main; me.bot = self; add_child(me); set_physics_process(false)
		if arg("mapedit") != "": me.run.call_deferred()
		elif arg("mapnet") != "": me.duo.call_deferred()
		else: me.pictures.call_deferred(arg("mapeditpics"))
	if arg("mudkinds") + arg("mudpics") != "":      # the four kinds of wet places
		var mt := MudTest.new(); mt.main = main; mt.bot = self; add_child(mt); set_physics_process(false)
		if arg("mudkinds") != "": mt.run.call_deferred()
		else: mt.shots.call_deferred(arg("mudpics"))
		return
	if arg("wet") + arg("wetpics") + arg("mud2") != "":      # mud and water have their own test file
		var wt := WetTest.new(); wt.main = main; wt.bot = self; add_child(wt); set_physics_process(false)
		if arg("wet") != "": wt.run.call_deferred()
		elif arg("mud2") != "": wt.duo.call_deferred()
		else: wt.pictures.call_deferred(arg("wetpics"))
	if arg("vehedit") + arg("vehpics") + arg("vehnet") != "":      # the vehicle editor has its own test file
		var vt := VehicleTest.new(); vt.main = main; vt.bot = self; add_child(vt); set_physics_process(false)
		if arg("vehedit") != "": vt.run.call_deferred()
		elif arg("vehnet") != "": vt.duo.call_deferred()
		else: vt.pictures.call_deferred(arg("vehpics"))
	if arg("trails2") + arg("trails3") != "": var tt := TrailSyncTest.new(); tt.main = main; add_child(tt); set_physics_process(false); tt.duo.call_deferred()
	if arg("perf") != "":
		var pt := PerfTest.new(); pt.main = main; pt.bot = self; add_child(pt); set_physics_process(false); pt.run.call_deferred()
	if arg("cost") != "":      # what the game costs
		var cs := CostTest.new(); cs.main = main; cs.bot = self; add_child(cs); set_physics_process(false); cs.run.call_deferred()
	if arg("hudpics") != "":      # the dashboard and the sound page
		main.menu._go(); active = true; main.save.up = {"ridgeback": {"lockers": 1}}; main.respawn_truck(true); set_physics_process(false); _hudpics.call_deferred(arg("hudpics"))
	if arg("bigmap") != "" and arg("plants") == "":      # the big map has its own test file
		var bt := BigTest.new(); bt.main = main; bt.bot = self; add_child(bt); set_physics_process(false); bt.run.call_deferred(arg("bigmap"))
	if arg("bigroads") != "" and arg("bigroads") != "1":      # the road editor: --bigroads=test, or --bigroads=FOLDER for pictures
		var rt := RoadsTest.new(); rt.main = main; add_child(rt); set_physics_process(false); rt.run.call_deferred(arg("bigroads"))
	if arg("wild") != "": var wt := WildTest.new(); wt.main = main; wt.bot = self; add_child(wt); set_physics_process(false); wt.run.call_deferred(arg("wild"))      # rocks and logs that lie around
	if arg("bigplay") != "":      # playing on the big map
		var bp := BigPlayTest.new(); bp.main = main; bp.bot = self; add_child(bp); set_physics_process(false); bp.run.call_deferred(arg("bigplay"))
	if arg("worldpics") + arg("bigworldpics") != "":      # how the world looks, always from the same spots
		var wp := WorldPics.new(); wp.main = main; wp.bot = self; add_child(wp); set_physics_process(false); wp.run.call_deferred(arg("worldpics") + arg("bigworldpics"))
	if arg("worldlook") != "": var wl := WorldLookTest.new(); wl.main = main; wl.bot = self; add_child(wl); set_physics_process(false); wl.run.call_deferred()
	if arg("plants") != "":      # tree and bush designs: --plants checks them, --plants=FOLDER with --bigmap=none takes their pictures
		var pl := PlantsTest.new(); pl.main = main; pl.bot = self; add_child(pl); set_physics_process(false); pl.run.call_deferred(arg("plants"))
	if arg("settle") != "": _settle.call_deferred()
	if arg("yard") != "": var ry := RockYardTest.new(); ry.main = main; ry.bot = self; add_child(ry); set_physics_process(false); ry.run.call_deferred(arg("yard"))      # the proving ground
	if arg("leaf") != "": var lt := LeafTest.new(); lt.main = main; lt.bot = self; add_child(lt); set_physics_process(false); lt.run.call_deferred(arg("leaf"))      # leaf springs and solid axles
	if arg("dev") != "" or arg("devpics") != "":
		var dt_ := DevTest.new(); dt_.main = main; dt_.bot = self; add_child(dt_); set_physics_process(false); dt_.run.call_deferred(); return
	if arg("looks") != "": var lt := LooksTest.new(); lt.main = main; add_child(lt); set_physics_process(false); lt.run.call_deferred()      # places, trailers and trucks: only their looks changed
	if arg("lookpics") != "": var lp := LooksPics.new(); lp.main = main; lp.bot = self; add_child(lp); set_physics_process(false); lp.run.call_deferred(arg("lookpics"))
	if arg("bigtrails") != "":      # side trails on a big map have their own test file
		var bs := BigTrailsTest.new(); bs.main = main; bs.bot = self; add_child(bs); set_physics_process(false); bs.run.call_deferred(arg("bigtrails"))
	if arg("qa") + arg("qa2") != "" and not QaTest.second:      # odd cases
		var qa := QaTest.new(); qa.main = main; qa.bot = self; add_child(qa); set_physics_process(false)
		if arg("qa") != "": qa.run.call_deferred()
		elif arg("qa2") == "both": qa.both.call_deferred()
		else: qa.duo.call_deferred(arg("qa2") == "host", arg("qa2"))
	if arg("menus") + arg("menupics") != "":      # every menu page
		var mt := MenuTest.new(); mt.main = main; mt.bot = self; add_child(mt); set_physics_process(false)
		if arg("menus") != "": mt.run.call_deferred()
		else: mt.pictures.call_deferred(arg("menupics"))
	if arg("crawl") != "":
		var ct := CrawlTest.new(); ct.main = main; ct.bot = self; add_child(ct); set_physics_process(false); ct.run.call_deferred()
	if arg("sound") != "":      # sounds have their own test file
		var snt := SoundTest.new(); snt.main = main; snt.bot = self; add_child(snt); set_physics_process(false); snt.run.call_deferred()
	if arg("tunnel") != "": var tt := TunnelTest.new(); tt.main = main; tt.bot = self; add_child(tt); set_physics_process(false); tt.duo.call_deferred()      # joining through a poor tunnel
	if arg("trail") != "":
		active = true; tr = int(arg("trail")); 
		if arg("truck") != "": main.save.truck = arg("truck")
		main.save.up = {main.save.truck: {"engine": 1, "tires": 1, "lift": 1, "lockers": 1, "winch": 1} if arg("upg") != "" else {}}; main.truck.damage = 0.0; main.respawn_truck(true)
		main.menu._go(); main.rev = arg("back") != ""; var a: Vector3 = main.rp(tr, 6); var b: Vector3 = main.rp(tr, 9); main.truck.place(a + Vector3.UP * 1.2, atan2(-(b.x - a.x), -(b.z - a.z))); main.begin_trail(tr, "reverse" if arg("back") != "" else ""); i = 8; last = a
		main.truck.mode = 2 if main.world.data.trails[tr].stars >= 3 else 1; main.truck.locked = arg("upg") != ""
func _physics_process(dt: float) -> void:
	if not active: return
	clock += dt
	var t: Truck = main.truck; var p := t.global_position; var L: int = main.world.data.trails[tr].pts.size()
	if main.trail < 0:
		net_done = true; active = false
		print("RESULT trail=%d %s DONE time=%.0f damage=%.2f helps=%d %s" % [tr, main.world.data.trails[tr].name, clock, t.damage, helps, str(log_)])
		if arg("net") == "": get_tree().quit()
		return
	if main.net.racing():      # wait at checkpoints like a person would
		var wait_: bool = main.net.run.here.has(main.net.me()); t.handbrake = wait_
		if wait_: t.throttle = 0.0; t.brake = 0.0; stuck = 0.0; return
	while i < L - 1 and Vector2(main.rp(tr, i).x - p.x, main.rp(tr, i).z - p.z).length() < 6.0: i += 1
	var g: Vector3 = main.rp(tr, i); var loc := t.global_transform.affine_inverse() * g
	t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1)
	var a: Vector3 = (main.rp(tr, i + 3) - main.rp(tr, i)).normalized(); var b: Vector3 = (main.rp(tr, i) - main.rp(tr, i - 3)).normalized(); var bend := 1.0 - a.dot(b)
	var want := (9.0 if main.world.data.trails[tr].stars < 3 else 4.5) / (1.0 + bend * 7.0)
	var v := t.speed(); t.throttle = clampf((want - v) * 0.7 + 0.12, 0, 1) if v < want else 0.0; t.brake = clampf((v - want - 1.0) * 0.5, 0, 0.8) if v > 1.0 else 0.0
	stuck += dt
	if p.distance_to(last) > 3.0: last = p; stuck = 0.0
	if stuck > 5.0 and stuck < 5.01 and arg("dbg") != "":
		var o := []
		for w in t.wheels: o.append("L%.0f mu%.2f sp%.1f slip%.1f len%.2f n%.2f" % [w.load, w.mu, w.spin, w.slip, w.length, w.normal.y])
		print("STUCK i=", i, " v=", snappedf(v,.01), " gas=", snappedf(t.throttle,.01), " gear=", t.gear, " rev=", t.reverse, " steer=", snappedf(t.steer_in,.1), " pitch=", snappedf(-t.global_basis.z.y,.01), " roll=", snappedf(t.global_basis.x.y,.01), " contacts=", t.get_contact_count(), " ", o)
	if stuck > 9.0:
		helps += 1; stuck = 0.0; log_.append([i, "up%.2f" % t.global_basis.y.y]); var q: Vector3 = main.rp(tr, i + 1); var q2: Vector3 = main.rp(tr, i + 3); t.place(q + Vector3.UP * 1.3, atan2(-(q2.x - q.x), -(q2.z - q.z)))
	if clock > 1500: print("RESULT trail=%d TIMEOUT at %d/%d helps=%d %s" % [tr, i, L, helps, str(log_)]); get_tree().quit()

## Pictures for checking the look: -- --shots=folder
func shoot(dir: String) -> void:
	var s := func(nm: String) -> void:
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); print("shot ", nm)
	await s.call("title"); main.menu._go(); main.hud._left = 0.0; active = true; main.save.up = {"ridgeback": {"lift": 2, "tires": 2, "lights": 1, "winch": 1, "armor": 1, "snorkel": 1}}
	for q in [] if arg("quick") != "" else [["forest", 1, 120, 10.0, 1.4], ["creek", 2, 170, 14.0, -2.3], ["rocks", 3, 200, 16.5, 2.4], ["ridge", 4, 420, 18.6, 1.1], ["summit", 5, 452, 11.0, 0.5], ["water", 0, 60, 9.0, 1.9]]:
		main.hour = q[3]; main.respawn_truck(true); var a: Vector3 = main.pt(q[1], q[2]); var b: Vector3 = main.pt(q[1], q[2] + 2)
		main.truck.place(a + Vector3.UP * 1.0, atan2(-(b.x - a.x), -(b.z - a.z))); main.truck.throttle = 0; main.truck.brake = 0; main.truck.lights_on = q[3] > 18.0
		main.cam_pos = a + main.truck.global_basis.z * 8 + Vector3.UP * 3; main.cam_look = a
		for k in 24: await get_tree().physics_frame
		main.cam_yaw = q[4]; main.cam_idle = 0.0
		for k in 24: await get_tree().physics_frame
		print(q[0], " truck at ", main.truck.global_position, " wanted ", a); main.cam_idle = 0.0; await s.call(q[0])
	main.respawn_truck(true); main.cam_yaw = 0.0; var ga: Vector3 = main.pt(5, 24); var gb: Vector3 = main.pt(5, 26); main.truck.place(ga + Vector3.UP, atan2(-(gb.x - ga.x), -(gb.z - ga.z))); for k in 30: await get_tree().physics_frame
	main.begin_trail(5); main.cam_pos = ga + main.truck.global_basis.z * 8 + Vector3.UP * 3; main.cam_look = ga; for k in 40: await get_tree().physics_frame
	await s.call("gates"); main.menu.show_map(); await s.call("map"); main.menu.back(); main.save.money = 5000; main.menu.show_garage(); await s.call("garage"); main.menu.show_pause(); await s.call("pause"); get_tree().quit()

## Checks of the rules: -- --self
func selftest() -> void:
	var ok := func(nm: String, good: bool, note := "") -> void: print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
	var wait := func(n_: int) -> void:
		for k in n_: await get_tree().physics_frame
	var idle := func() -> void: main.truck.throttle = 0.0; main.truck.brake = 0.0; main.truck.steer_in = 0.0; main.truck.handbrake = false; main.truck.winching = false
	main.menu._go(); active = true; main.save.money = 20000; main.save.up = {}; main.respawn_truck(true); idle.call(); await wait.call(240)
	var t: Truck = main.truck; var p := t.global_position; await wait.call(360); ok.call("sits still on flat ground", t.global_position.distance_to(p) < 0.05, "moved %.3f m" % t.global_position.distance_to(p))
	var hi := 20
	for i_ in range(20, 700): 
		if main.pt(5, i_ + 2).y - main.pt(5, i_ - 2).y > main.pt(5, hi + 2).y - main.pt(5, hi - 2).y: hi = i_
	var a: Vector3 = main.pt(5, hi); var b: Vector3 = main.pt(5, hi + 3); t.place(a + Vector3.UP * 1.1, atan2(-(b.x - a.x), -(b.z - a.z)), main.world.normal(a.x, a.z)); await wait.call(240); p = t.global_position; await wait.call(480); ok.call("holds on a hill", t.global_position.distance_to(p) < 0.2, "moved %.3f m, slope %.2f" % [t.global_position.distance_to(p), -t.global_basis.z.y])
	main.to_camp(); await wait.call(200); t.mode = 1; t.throttle = 1.0; var top := 0.0; var z60 := 0.0
	t.place(Vector3(30, main.world.height(30, -118) + 1, -118), -PI * 0.5); await wait.call(120)
	for k in 480: await get_tree().physics_frame; top = maxf(top, t.speed())
	ok.call("accelerates", top > 10.0, "%.0f mph after 4 s" % (top * 2.237)); t.throttle = 0.0; t.brake = 1.0; var s0 := t.speed(); var d0 := t.global_position; var n2 := 0
	while t.speed() > 0.7 and n2 < 900: await get_tree().physics_frame; n2 += 1
	ok.call("brakes", n2 < 500, "from %.0f mph in %.1f m" % [s0 * 2.237, d0.distance_to(t.global_position)]); await wait.call(240); ok.call("reverses", t.speed() < -1.0, "%.1f" % t.speed()); idle.call()
	t.place(Vector3(40, 12.3, 95), 0.0); await wait.call(600); ok.call("floods in the lake", t.flooded, "depth %.1f" % t.depth); main.recover(); await wait.call(200); ok.call("tow brings it to dry land", main.world.water_depth(t.global_position) <= 0.05 and not t.flooded)
	main.to_camp(); await wait.call(120); var before := t.damage; t.linear_velocity = Vector3(0, 0, 0); t.place(Vector3(46, main.world.height(46, -132) + 0.9, -132), PI * 0.5); await wait.call(60); t.linear_velocity = Vector3(-14, 0, 0); await wait.call(200); ok.call("crash hurts the truck", t.damage > before + 0.02, "damage %.2f" % t.damage)
	main.save.up = {"ridgeback": {"winch": 1}}; main.respawn_truck(true); var tree := Vector3.ZERO
	for i_ in range(0, main.world.trees.size(), 5):
		var q := Vector3(main.world.trees[i_], main.world.trees[i_ + 1], main.world.trees[i_ + 2])
		if q.distance_to(main.pt(0, 20)) < 60: tree = q; break
	var fr := tree + Vector3(0, 0, 14); fr.y = main.world.height(fr.x, fr.z) + 1.0; t.place(fr, 0.0); await wait.call(200); var hooked := t.winch_attach(); var l0 := t.global_position.distance_to(t.winch_point); t.winching = true; await wait.call(480); ok.call("winch hooks and pulls", hooked and l0 - t.global_position.distance_to(t.winch_point) > 2.0, "from %.1f to %.1f m" % [l0, t.global_position.distance_to(t.winch_point)]); idle.call()
	var l: Dictionary = main.world.data.landmarks[0]; var m0: int = main.save.money; t.place(Vector3(l.pos[0] + 14, main.world.height(l.pos[0] + 14, l.pos[2]) + 1.2, l.pos[2]), 0.0); await wait.call(20); ok.call("finding a place pays", main.save.found.has(l.name) and main.save.money == m0 + int(Pay.D.place))
	var c: Vector3 = main.world.crate_nodes[3].position; m0 = main.save.money; t.place(c + Vector3(2.5, 1.2, 0), 0.0); await wait.call(20); ok.call("crate pays once", main.save.money == m0 + int(Pay.D.crate) and not main.world.crate_nodes[3].visible)
	t.place(t.global_position + Vector3.UP, 0.0); t.global_basis = Basis(Vector3.FORWARD, PI); t.move_to = Transform3D(Basis(Vector3.FORWARD, PI), t.global_position); await wait.call(300); main.recover(); await wait.call(240); ok.call("recover flips it upright", t.global_basis.y.y > 0.75)
	active = false; main.store(); var keep: int = main.save.money; main.save.money = 1; main._load(); ok.call("save and load", int(main.save.money) == keep and main.save.found.size() == 1 and main.save.crates.size() == 1); main._discover(); ok.call("loaded crate stays collected", int(main.save.money) == keep)
	for id in Truck.TRUCKS: main.save.truck = id; main.save.up[id] = {"engine": 3, "tires": 3, "lift": 3, "lockers": 1, "winch": 1, "armor": 2, "snorkel": 1, "lights": 1}; main.respawn_truck(true); active = true; idle.call(); await wait.call(300); ok.call(id + " fully upgraded sits level", t.global_basis.y.y > 0.97 and t.linear_velocity.length() < 0.2)
	main.new_game(); main.menu.show_garage(); main.menu.back(); main.menu.show_map(); main.menu.back(); main.menu.show_pause(); main.menu.back(); ok.call("menus open and close", not get_tree().paused); DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()

## Checks the truck folders, and that broken ones are skipped without harm: -- --trucks
func trucktest() -> void:
	var ok := func(nm: String, good: bool, note := "") -> void: print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
	ok.call("all the trucks are there, in order", Truck.TRUCKS.keys() == ["ridgeback", "homesteader", "xj", "yj", "oldmule", "k10_no_roll", "yj_no_roll"], str(Truck.TRUCKS.keys()))
	for id in Truck.TRUCKS:
		if not Truck.TRUCKS[id].has("model"): continue
		var m := TruckLibrary.open_model(Truck.TRUCKS[id].model); var want := TruckLibrary.PARTS.duplicate()
		for l in Truck.TRUCKS[id].upgrades.values(): for x in l: want.append_array(x.parts)
		ok.call(id + " model has every part it needs", m != null and want.all(func(p): return m.find_child(p, true, false) != null)); if m: m.free()
	var root := "user://truck_test"; DirAccess.make_dir_recursive_absolute(root); var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://trucks/xj/truck.json")); good.id = "fine"; good.model = "a.glb"
	var bin := FileAccess.get_file_as_bytes("res://trucks/xj/xj.glb"); var bad := {"nothing": null, "notjson": "{ nope", "list": "[1, 2]", "huge": " ".repeat(70000)}
	for q in [["taken", "id", "yj"], ["badid", "id", "../x"], ["idnum", "id", 7], ["noname", "name", ""], ["heavy", "mass", 1e9], ["light", "mass", -5], ["words", "torque", "lots"], ["inf", "base", "1e999"], ["point", "eye", [1, 2]], ["far", "cable", [0, 0, 400]], ["path", "model", "../xj/xj.glb"], ["other", "model", "res://trucks/xj/xj.glb"], ["script", "model", "a.gd"], ["gone", "model", "b.glb"],
			["nohull", "hull", []], ["hull", "hull", [3]], ["hitch", "hitch", 4], ["paint", "paint", 99], ["ups", "upgrades", {"wings": []}], ["level", "upgrades", {"winch": [5]}], ["parts", "upgrades", {"winch": [{"parts": [1]}]}], ["rod", "upgrades", {"winch": [{"rods": [{"from": [0, 0, 0], "to": [0, 0, 0], "thick": 0.1}]}]}], ["mat", "materials", {"x": 1}]]:
		var d := good.duplicate(true); d[q[1]] = q[2]; bad[q[0]] = JSON.stringify(d).replace('"1e999"', "1e999")
	for k in good:
		if not k in ["order", "paint", "spin", "lift", "weight_height", "sits", "materials", "upgrades"]: var d := good.duplicate(true); d.erase(k); bad["no_" + k] = JSON.stringify(d)
	bad.zfine = JSON.stringify(good)
	for k in bad:
		DirAccess.make_dir_recursive_absolute(root + "/" + k)
		if bad[k] != null: FileAccess.open(root + "/" + k + "/truck.json", FileAccess.WRITE).store_string(bad[k])
		if bin.size() > 0: FileAccess.open(root + "/" + k + "/a.glb", FileAccess.WRITE).store_buffer(bin)
	var t := Truck.TRUCKS.duplicate(); TruckLibrary.read_root(root, t); TruckLibrary.read_root("user://no_such_place", t)
	if bin.is_empty(): ok.call("broken truck folders are skipped", t.size() == 7)      # an exported game has no loose .glb to copy
	else:
		ok.call("%d broken truck folders are skipped, the good one is read" % (bad.size() - 1), t.size() == 8 and t.has("fine")); Truck.TRUCKS.fine = t.fine
		var t2: Truck = main.truck; t2.setup(main, "fine", {"winch": 1, "armor": 2}, Color.RED, 0.0); ok.call("a truck from another folder can be built", t2.body_node.find_child("winch", true, false).mesh != null and t2.wheels.size() == 4); Truck.TRUCKS.erase("fine")
	main.save.truck = "not_here"; main.respawn_truck(true); ok.call("a save with a missing truck gets the first one", main.truck.id == "ridgeback" and main.save.truck == "ridgeback")
	for k in bad:
		for f in ["/truck.json", "/a.glb", ""]: DirAccess.remove_absolute(root + "/" + k + f)
	DirAccess.remove_absolute(root); get_tree().quit()

## Close looks at one truck: -- --look=folder --truck=xj   (the K10 if no truck is named)
func look(dir: String) -> void:
	main.menu._go(); main.hud._left = 0.0; active = true; main.hud.modulate.a = 0.0; main.hour = 10.5
	var id := arg("truck") if arg("truck") != "" else "ridgeback"; main.save.truck = id; var built := {"lift": 2, "tires": 2, "lights": 1, "winch": 1, "armor": 2, "snorkel": 1}
	for q in [["stock_front", {}, 2.5, 0.05], ["stock_side", {}, 1.57, 0.05], ["stock_rear", {}, 0.65, 0.05], ["built_front", built, 3.9, -0.12], ["built_side", built, 1.57, 0.05], ["built_rear", built, 0.65, -0.12], ["flex", {"lift": 2, "tires": 2, "lights": 1}, 1.2, -0.2]]:
		main.set_process(true); main.save.up = {id: q[1]}; main.respawn_truck(true)
		if q[0] == "flex": var a: Vector3 = main.pt(3, 120); main.truck.place(a + Vector3.UP * 1.2, 2.2)
		main.cam_pos = main.truck.global_position + Vector3(4, 2, 4)
		for k in 90: await get_tree().physics_frame; main.cam_yaw = q[2]; main.cam_pitch = q[3]; main.cam_idle = 0.0
		var c: Camera3D = main.cam; main.set_process(false); var tp: Vector3 = main.truck.global_position; c.fov = 42; c.global_position = tp + Vector3(sin(q[2]) * 7.5, 1.5, cos(q[2]) * 7.5); c.look_at(tp + Vector3.UP * 0.45)
		for k in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/" + q[0] + ".png"); print("shot ", q[0])
	get_tree().quit()

## Plays the whole game with a pretend controller: -- --pad   (or --pad=folder to also save pictures)
func padtest(dir: String) -> void:
	var ok := func(nm: String, good: bool, note := "") -> void: print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
	var wait := func(n_: int) -> void:
		for k in n_: await get_tree().process_frame
	var tap := func(b: int) -> void:
		for down in [true, false]:
			var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; e.pressure = float(down); Input.parse_input_event(e); await wait.call(3)
	var push := func(a: int, v: float) -> void:
		var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; Input.parse_input_event(e); await wait.call(2)
	var snap := func(nm: String) -> void:
		if dir == "1": return
		await wait.call(3); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png")
	var focus := func() -> String:
		var f := get_viewport().gui_get_focus_owner(); return f.text if f is Button else ""
	var m: Menu = main.menu; var t: Truck = main.truck; main.new_game(); m.show_title(); await wait.call(5)
	var down_to := func(nm: String) -> bool:
		for k in 12: if focus.call() != nm: await tap.call(JOY_BUTTON_DPAD_DOWN)
		return focus.call() == nm
	await snap.call("pad_title"); ok.call("title: D-pad moves down to Settings", await down_to.call("Settings"), focus.call()); await tap.call(JOY_BUTTON_A)
	await tap.call(JOY_BUTTON_A); ok.call("A opens Settings, then Controls", m.page == "help"); await snap.call("pad_help"); await tap.call(JOY_BUTTON_DPAD_DOWN); ok.call("the next section shows at once", SettingsPages.part == 1 and focus.call() == "On the trail", focus.call()); await tap.call(JOY_BUTTON_B); await down_to.call("Options"); await tap.call(JOY_BUTTON_A)
	for k in 2: await push.call(JOY_AXIS_LEFT_Y, -1.0); await push.call(JOY_AXIS_LEFT_Y, 0.0)
	var r0: bool = main.settings.rumble; await tap.call(JOY_BUTTON_A); ok.call("stick moves up, A switches rumble and stays there", main.settings.rumble != r0 and focus.call().begins_with("Controller rumble"), focus.call()); await tap.call(JOY_BUTTON_A)
	await tap.call(JOY_BUTTON_B); ok.call("B goes back to Settings", m.page == "settings"); await tap.call(JOY_BUTTON_B); ok.call("and to the title", m.page == "title"); await tap.call(JOY_BUTTON_A); ok.call("A starts driving", main.state == "play" and not m.is_open(), focus.call())
	await wait.call(120); await snap.call("pad_drive"); await tap.call(JOY_BUTTON_DPAD_LEFT); ok.call("D-pad left opens the garage at camp", m.page == "garage"); m.main.save.money = 20000; m.show_garage(); await wait.call(3); await snap.call("pad_garage")
	for k in 3: await tap.call(JOY_BUTTON_DPAD_LEFT)
	var seen := {get_viewport().gui_get_focus_owner(): true}; var todo := seen.keys()
	while todo.size() > 0:
		var c: Control = todo.pop_back()
		for side in 4:
			var o := c.find_valid_focus_neighbor(side)
			if o and not seen.has(o): seen[o] = true; todo.append(o)
	ok.call("garage stays open and every button can be reached", m.page == "garage" and seen.size() == m._buttons().size(), "%d of %d  %s" % [seen.size(), m._buttons().size(), m._buttons().filter(func(b): return not seen.has(b)).map(func(b): return "%s %s" % [b.text.get_slice("\n", 0), b.get_global_rect()])])
	for b in m._buttons():
		if b.get_meta("part", "") == "winch" and b.text == "+": b.grab_focus()
	await snap.call("pad_garage_winch"); await tap.call(JOY_BUTTON_A); ok.call("A buys the winch and stays on it", t.level("winch") == 1 and focus.call() == "+" and get_viewport().gui_get_focus_owner().get_meta("part") == "winch", focus.call())
	await tap.call(JOY_BUTTON_DPAD_LEFT); ok.call("left of plus is minus", focus.call() == "−", focus.call()); await tap.call(JOY_BUTTON_A); ok.call("minus takes the winch off, free", t.level("winch") == 0 and Shop.next(main.save, main.save.truck, "winch").state == "free"); var cash: int = main.save.money; await tap.call(JOY_BUTTON_DPAD_RIGHT); await tap.call(JOY_BUTTON_A); ok.call("and it goes back on for nothing", t.level("winch") == 1 and int(main.save.money) == cash, "%d, %s" % [t.level("winch"), focus.call().get_slice("\n", 0)])
	var shelf := {"money": 99999, "up": {}, "have": {}}; var id_ := "ridgeback"; var say := func(k: String) -> String: return Shop.next(shelf, id_, k).state
	ok.call("tires 1 fit without lift, tires 2 do not", Shop.up(shelf, id_, "tires") and say.call("tires") == "locked" and not Shop.up(shelf, id_, "tires") and Shop.next(shelf, id_, "tires").need == "Suspension lift 1", str(Shop.next(shelf, id_, "tires")))
	ok.call("tires 2 with lift 1, tires 3 with lift 2", Shop.up(shelf, id_, "lift") and Shop.up(shelf, id_, "tires") and say.call("tires") == "locked" and Shop.up(shelf, id_, "lift") and Shop.up(shelf, id_, "tires") and Shop.on(shelf, id_, "tires") == 3)
	var paid_: int = 99999 - int(shelf.money); var told := Shop.down(shelf, id_, "lift"); ok.call("less lift takes the tires down with it, and says so", Shop.on(shelf, id_, "lift") == 1 and Shop.on(shelf, id_, "tires") == 2 and "Tires" in told, told); Shop.up(shelf, id_, "lift"); Shop.up(shelf, id_, "tires"); ok.call("what was bought goes back on free", Shop.on(shelf, id_, "tires") == 3 and 99999 - int(shelf.money) == paid_ and paid_ == 500 + 1200 + 2600 + 700 + 1500, "$%d" % paid_)
	ok.call("everything else goes on in any order", ["engine", "lockers", "winch", "armor", "snorkel", "lights"].all(func(k): return Shop.up(shelf, id_, k)))
	for k in 2: await tap.call(JOY_BUTTON_DPAD_LEFT)
	ok.call("left of the parts is their section", focus.call() == "Upgrades", focus.call()); await tap.call(JOY_BUTTON_DPAD_DOWN); ok.call("down shows the trucks at once", GaragePage.part == 1 and focus.call() == "Trucks", focus.call()); await tap.call(JOY_BUTTON_DPAD_RIGHT); await tap.call(JOY_BUTTON_DPAD_DOWN); ok.call("right goes in, and up and down stay there", GaragePage.part == 1 and focus.call() in VehicleFiles.game.keys().map(func(k): return Truck.TRUCKS[k].name), focus.call())
	await tap.call(JOY_BUTTON_B); ok.call("B leaves the garage", not m.is_open())
	await until(func(): return main.jobs.known(), 30.0); await tap.call(JOY_BUTTON_BACK); ok.call("Back opens the map", m.page == "map"); var a0: Vector2 = m.map_rect.aim; await push.call(JOY_AXIS_LEFT_X, 1.0); await wait.call(40); await push.call(JOY_AXIS_LEFT_X, 0.0); ok.call("stick moves the crosshair", m.map_rect.aim.x > a0.x + 0.05); await tap.call(JOY_BUTTON_A); ok.call("A sets a marker", main.waypoint != null); await snap.call("pad_map"); await tap.call(JOY_BUTTON_X); ok.call("X clears it", main.waypoint == null)
	var jobs: Jobs = main.jobs; jobs.wipe(); jobs.quiet = true
	for k in 40:
		if jobs.board.is_empty(): jobs.add(jobs.offer("supply", t.global_position, 100.0, 900.0), false)
	var j: Dictionary = jobs.board[0]; m.map_rect.aim = (m.map_rect.to(jobs.of(j).spot(j)) - m.map_rect._r().position) / m.map_rect._r().size + Vector2(0.004, 0); await tap.call(JOY_BUTTON_A); ok.call("A on an objective follows it", jobs.tracked == j.id and main.waypoint == null); await tap.call(JOY_BUTTON_A); ok.call("A again stops following", jobs.tracked == 0); await tap.call(JOY_BUTTON_A); await tap.call(JOY_BUTTON_X); ok.call("X stops following too", jobs.tracked == 0); jobs.wipe(); await tap.call(JOY_BUTTON_BACK); ok.call("Back closes the map", not m.is_open())
	t.place(Vector3(30, main.world.height(30, -118) + 1, -118), -PI * 0.5); await wait.call(120); await push.call(JOY_AXIS_TRIGGER_RIGHT, 1.0); await wait.call(180); ok.call("right trigger drives", t.speed() > 5.0, "%.0f mph" % (t.speed() * 2.237)); await push.call(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	t.mode = 1; main.settings.pedals = {}; await push.call(JOY_AXIS_TRIGGER_RIGHT, 0.5); await wait.call(4); var half: float = t.throttle; main.settings.pedals = {"soft": 0.8, "most": 0.5}; await wait.call(4); var less: float = t.throttle; await push.call(JOY_AXIS_TRIGGER_RIGHT, 1.0); await wait.call(4); var top_: float = t.throttle; main.settings.pedals = {"build": 0.5}; await push.call(JOY_AXIS_TRIGGER_RIGHT, 0.0); await wait.call(4); await push.call(JOY_AXIS_TRIGGER_RIGHT, 1.0); await wait.call(18); var grows: float = t.throttle; await push.call(JOY_AXIS_TRIGGER_RIGHT, 0.0); await wait.call(4)
	ok.call("trigger feel: half a pull is gentle, sliders change it, gas builds up, letting go is at once", half > 0.2 and half < 0.35 and less < 0.12 and absf(top_ - 0.5) < 0.01 and grows > 0.15 and grows < 0.6 and t.throttle == 0.0, "%.2f %.2f %.2f %.2f" % [half, less, top_, grows]); main.settings.pedals = {}
	m.show_triggers(); await wait.call(3); var first_: float = Pedals.of(main.settings, "soft"); await tap.call(JOY_BUTTON_DPAD_RIGHT); await tap.call(JOY_BUTTON_DPAD_RIGHT); ok.call("the Trigger feel page works with the D-pad", Pedals.of(main.settings, "soft") > first_, "%.2f" % Pedals.of(main.settings, "soft")); await tap.call(JOY_BUTTON_B); ok.call("B goes back to Settings", m.page == "settings"); m.back(); m.back(); main.settings.pedals = {}; await wait.call(3)
	await push.call(JOY_AXIS_LEFT_X, 1.0); await wait.call(5); ok.call("left stick steers right", t.steer_in < -0.9); await push.call(JOY_AXIS_LEFT_X, 0.0)
	await push.call(JOY_AXIS_TRIGGER_LEFT, 1.0); await wait.call(300); ok.call("left trigger brakes, then reverses", t.speed() < -1.0); await push.call(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var p: Vector3 = main.starts[1]; t.place(p + Vector3.UP * 1.2, 0.0); await wait.call(60); await tap.call(JOY_BUTTON_B); ok.call("B starts a trail", main.trail == 1)
	t.winch_point = t.global_position + Vector3(0, 0, -12); t.winch_on = true; await snap.call("pad_winch"); await tap.call(JOY_BUTTON_B); ok.call("B lets go of the winch, trail keeps going", not t.winch_on and main.trail == 1); await tap.call(JOY_BUTTON_B); ok.call("B leaves the trail", main.trail == -1)
	m.show_together(); await wait.call(3); var trip := []
	for k in 6: await tap.call(JOY_BUTTON_DPAD_DOWN); trip.append(focus.call())
	ok.call("Play together page works with the D-pad", "Join" in trip and "Back" in trip, str(trip)); m.back(); m.back(); await wait.call(3)
	await tap.call(JOY_BUTTON_START); ok.call("Start pauses", m.page == "pause"); await snap.call("pad_pause")
	var hid: bool = Secrets.hidden(main.save, "yj_no_roll")
	for q in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_BACK]: await tap.call(q)
	var early: bool = Secrets.hidden(main.save, "yj_no_roll"); await tap.call(JOY_BUTTON_START); ok.call("the secret code opens the No-Roll trucks", hid and early and not Secrets.hidden(main.save, "yj_no_roll") and not Secrets.hidden(main.save, "k10_no_roll") and not m.is_open(), "page %s" % m.page)
	ok.call("a problem report carries the facts and nothing private", "Version" in m.report_link().uri_decode() and not "home" in m.report_link() and not "Users" in m.report_link() and m.report_link().length() < 1500, m.report_link().uri_decode().replace("\n", " | ")); await tap.call(JOY_BUTTON_START)
	for k in 9:
		if focus.call() == "Logbook": break
		await tap.call(JOY_BUTTON_DPAD_DOWN)
	await tap.call(JOY_BUTTON_A); ok.call("the Logbook opens from the pause menu", m.page == "log"); var pages := []
	for k in 5: pages.append([focus.call(), m.log_page]); await snap.call("pad_log%d" % k); await tap.call(JOY_BUTTON_DPAD_DOWN); await tap.call(JOY_BUTTON_A)
	ok.call("every Logbook page is reached with the D-pad, and Back too", pages == [["Trails", 0], ["Objectives", 1], ["Trucks", 2], ["Places", 3], ["Side trails", 4]] and m.page == "pause", str(pages)); await tap.call(JOY_BUTTON_START); await tap.call(JOY_BUTTON_START)
	m.log_page = 0; m.show_log(); await wait.call(3); await tap.call(JOY_BUTTON_B); ok.call("B goes back from the Logbook", m.page == "pause"); await tap.call(JOY_BUTTON_START); ok.call("Start unpauses", not get_tree().paused)
	main._on_pad_change(main.pad, false); ok.call("unplugging pauses the game", m.page == "pause" and not main.using_pad); m.back()
	var e := InputEventKey.new(); e.physical_keycode = KEY_T; e.pressed = true; Input.parse_input_event(e); await wait.call(3); ok.call("keyboard hints come back", main.say("F", "X") == "F")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(0))); get_tree().quit()

## Checks the save slots. Uses the real slots, so it refuses to run where saves exist: -- --saves
func savetest(dir: String) -> void:
	var ok := func(nm: String, good: bool, note := "") -> void: print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
	var press := func(start: String, nth := 0) -> void:
		for b in main.menu._buttons():
			if b.text.begins_with(start):
				if nth == 0: b.grab_focus(); b.pressed.emit(); break
				nth -= 1
		await get_tree().process_frame; await get_tree().process_frame
	var snap := func(nm: String) -> void:
		if dir == "1": return
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png")
	for n_ in range(1, main.SLOTS + 1):
		if main.used(n_): print("Saves exist here, not testing"); get_tree().quit(); return
	var m: Menu = main.menu; main.slot = 1; m.show_title(); await press.call("Start driving"); main.save.money = 1111; main.save.crates = [3]; main._discover(); main.save.truck = "homesteader"; main.save.owned.append("homesteader"); main.truck.damage = 0.4; m.show_pause()
	ok.call("first game is Save 1", main.used(1) and int(main.peek(1).money) == 1111)
	m.show_saves(); await get_tree().process_frame; await snap.call("saves"); ok.call("current save has no delete button", m.page == "saves" and m._buttons().filter(func(b): return b.text == "Delete").is_empty())
	await press.call("Save 3"); ok.call("new game in an empty slot starts clean", main.slot == 3 and main.state == "play" and not m.is_open() and int(main.save.money) == int(Pay.D.start) and main.truck.id == "ridgeback" and main.truck.damage == 0.0 and main.world.crate_nodes[3].visible)
	ok.call("Save 1 was not touched", int(main.peek(1).money) == 1111)
	main.save.money = 3333; m.show_pause(); await press.call("Main menu"); await press.call("Saves"); await press.call("Save 1"); ok.call("switching brings everything back", int(main.save.money) == 1111 and main.truck.id == "homesteader" and absf(main.truck.damage - 0.4) < 0.01 and not main.world.crate_nodes[3].visible); ok.call("Save 3 was kept", int(main.peek(3).money) == 3333)
	m.show_pause(); await press.call("Main menu"); await press.call("Saves"); m.back(); ok.call("back returns to the title", m.page == "title"); await press.call("Saves"); await press.call("Delete", 1); ok.call("one press does not delete", main.used(3)); m._buttons()[-1].grab_focus(); await get_tree().process_frame; await press.call("Delete", 1); ok.call("moving away calls it off", main.used(3)); await snap.call("saves_delete"); await press.call("Press again"); ok.call("second press deletes", not main.used(3) and main.used(1))
	await press.call("Delete"); await press.call("Press again"); m.back(); await get_tree().process_frame; ok.call("with no saves the title says Start driving", m.page == "title" and m._buttons()[0].text == "Start driving"); await press.call("Start driving"); ok.call("deleted progress is really gone", int(main.save.money) == int(Pay.D.start), "$%d" % int(main.save.money)); get_tree().quit()

## Playing together, with test drivers. Start one host and some friends, each with its own save folder, at normal speed:
## -- --net=host --n=3 --run=1     and, twice,     -- --net=127.0.0.1:7777 --n=3 --run=1 --me=Ben
var net_done := false
func until(f: Callable, secs: float) -> bool:
	var stop := Time.get_ticks_msec() + int(secs * 1000)
	while not f.call():
		if Time.get_ticks_msec() > stop: return false
		await get_tree().process_frame
	return true
func nettest() -> void:
	var say := func(s: String) -> void: print("%s: %s" % [arg("me") if arg("me") != "" else "Host", s])
	var ok := func(nm: String, good: bool, note := "") -> void: say.call("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
	var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
	var net: Net = main.net; var is_host := arg("net") == "host"; var n_ := int(arg("n")); main.settings.name = arg("me") if arg("me") != "" else "Host"
	var kinds := Truck.TRUCKS.keys(); main.save.truck = kinds[0 if is_host else main.settings.name.length() % 3]; main.save.up = {main.save.truck: {"tires": 1, "lights": 1}}; main.respawn_truck(true); main.menu.show_together(); await wait.call(0.2)
	if arg("trailers") != "": main.save.money = 9000; net.haul.buy(); net.haul.mine.follow(main.truck)      # everybody brings a trailer
	if is_host: main.menu._host()
	else: net.join(arg("net"))
	ok.call("connects", await until(func(): return net.on, 15.0), net.note)
	if not net.on: get_tree().quit(); return
	ok.call("sees everyone", await until(func(): return net.players.size() == n_ and net.ghosts.size() == n_ - 1, 40.0), "%d players" % net.players.size()); await wait.call(1.5)
	ok.call("friends' trucks show up", net.ghosts.values().all(func(g): return g.visible))
	ok.call("menus do not freeze the game", not get_tree().paused); main.menu.show_pause(); ok.call("pause menu does not freeze it either", not get_tree().paused); main.menu.back()
	tr = int(arg("run"))
	if is_host: main.truck.place(main.starts[tr] + Vector3.UP, 0.0); await wait.call(0.5); net.press(main.near_start())
	ok.call("call to line up arrives", await until(func(): return net.run.state == "gather", 10.0)); await wait.call(0.5)
	if not is_host: ok.call("hint names the trail", "line up" in net.line(-1), net.line(-1)); net.press(-1)
	ok.call("countdown starts when all are lined up", await until(func(): return net.run.state == "count", 15.0)); await wait.call(1.5)
	var near := 1e9
	for g in net.ghosts.values(): near = minf(near, g.global_position.distance_to(main.truck.global_position))
	ok.call("lined up side by side, not inside each other", near > 3.0 and (near < 6.0 or arg("trailers") != "" and near < 17.0), "%.1f m apart" % near); ok.call("held until go", main.truck.linear_velocity.length() < 0.3)
	ok.call("everyone starts", await until(func(): return main.trail == tr, 10.0)); var money0: int = main.save.money
	main.truck.mode = 1; i = 14; last = main.truck.global_position; stuck = 0.0; clock = 0.0; active = true; set_physics_process(true)
	if arg("quitat") != "": await until(func(): return main.gate >= int(arg("quitat")), 200.0); say.call("QUITS at checkpoint %d" % main.gate); net.leave(); get_tree().quit(); return
	# watch how smoothly friends move: the biggest step away from where their speed says they should be
	var worst := 0.0; var sum := 0.0; var count := 0; var was := {}; var waited := false; var t1 := Time.get_ticks_usec(); var ended := false; var stop := Time.get_ticks_msec() + 420000
	while not ended and Time.get_ticks_msec() < stop:
		await get_tree().process_frame
		var t2 := Time.get_ticks_usec(); var dt := (t2 - t1) / 1e6; t1 = t2; waited = waited or net.racing() and net.run.here.has(net.me())
		for id in net.ghosts:
			var g: Truck = net.ghosts[id]
			if was.has(id) and dt < 0.05:
				var off: float = (g.global_position - was[id] - g.last_vel * dt).length(); sum += off; count += 1; worst = maxf(worst, off)
			was[id] = g.global_position
		ended = net_done
	ok.call("group finishes the trail", ended and main.save.trails.size() == 1, "waited for friends: %s" % waited); ok.call("own save gets paid", main.save.money > money0, "+$%d" % (main.save.money - money0)); ok.call("friends move smoothly", sum / maxi(count, 1) < 0.03, "average %.1f mm off per frame, worst %.2f m" % [sum / maxi(count, 1) * 1000, worst])
	await wait.call(2.0 if is_host else 0.5); 
	if is_host: net.leave(); await wait.call(0.3)
	else: ok.call("host leaving drops us back to solo", await until(func(): return not net.on, 12.0) and main.state == "play" and net.ghosts.is_empty(), net.note)
	get_tree().quit()

## The odd cases, with two players: -- --edge=host and -- --edge=join   (--pics=FOLDER on a host with a window saves pictures)
func edgetest() -> void:
	var is_host := arg("edge") == "host"; var ok := func(nm: String, good: bool, note := "") -> void: print("%s: CHECK %s %s  %s" % ["Host" if is_host else "Ben", "ok  " if good else "FAIL", nm, note])
	var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
	var snap := func(nm: String) -> void:
		if arg("pics") == "": return
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(arg("pics") + "/" + nm + ".png")
	var net: Net = main.net; main.settings.name = "Sam" if is_host else "Ben"; main.menu.show_together(); await wait.call(0.3); await snap.call("net_menu")
	if is_host:
		main.menu._host(); ok.call("host starts", net.on and main.state == "play"); await until(func(): return net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 90.0)
		main.truck.place(main.starts[1] + Vector3.UP, 0.0); await wait.call(1.0); main.menu.show_together(); await snap.call("net_players"); main.menu._buttons()[0].pressed.emit(); ok.call("Keep driving closes the page", not main.menu.is_open())
		net.press(main.near_start()); await wait.call(1.0); ok.call("waits for the friend", net.run.state == "gather" and "without them" in net.line(-1), net.line(-1)); net.press(-1)
		ok.call("second press goes without them", await until(func(): return net.racing() and main.trail == 1, 30.0)); ok.call("friend can join late", await until(func(): return net.run.who.size() == 2, 60.0)); await wait.call(2.5); await snap.call("net_trail")
		ok.call("a friend's recovery counts for the group", await until(func(): return net.run.helps == 1 and main.trail_help == 1, 30.0)); main.menu.show_map(); await snap.call("net_map"); main.menu.back()
		ok.call("friend can drop out", await until(func(): return net.run.who.size() == 1, 60.0)); ok.call("host keeps going", main.trail == 1)
		var stop := Time.get_ticks_msec() + 90000
		while main.trail == 1 and Time.get_ticks_msec() < stop:
			var g: int = main.gates[mini(main.gate, main.gates.size() - 1)]; main.truck.place(main.pt(1, g) + Vector3.UP, 0.0); await wait.call(0.15)
		ok.call("finishes with silver after one recovery", main.save.trails.has("Timber Run") and int(main.save.trails["Timber Run"].medal) == 2)
		await until(func(): return net.players.size() == 1, 60.0); await until(func(): return net.players.size() == 2, 20.0); await until(func(): return net.players.size() == 1, 20.0); await wait.call(8.0); net.leave(); get_tree().quit(); return
	net.join("not a real address"); ok.call("bad address says so", not net.on and net.joining <= 0.0 and net.note != "", net.note)
	net.join("127.0.0.1"); ok.call("joins", await until(func(): return net.on, 30.0), net.note); await until(func(): return net.run.state == "gather", 120.0); ok.call("not dragged in", main.trail < 0)
	await until(func(): return net.run.state == "go", 60.0); main.truck.place(main.starts[0] + Vector3.UP, 0.0); await wait.call(0.5); ok.call("is offered to join late", "join the group" in net.line(main.near_start()), net.line(main.near_start())); net.press(main.near_start())
	ok.call("lands on the trail", await until(func(): return main.trail == 1, 10.0)); await wait.call(6.0); ok.call("next to the host", net.ghosts[1].global_position.distance_to(main.truck.global_position) < 20.0, "%.0f m" % net.ghosts[1].global_position.distance_to(main.truck.global_position))
	main.recover(); await wait.call(8.0); main.quit_trail(); ok.call("leaves the run but stays in the game", await until(func(): return main.trail < 0, 10.0) and net.on)
	await until(func(): return net.run.done, 100.0); net.leave(); ok.call("leaving is clean", not net.on and net.ghosts.is_empty() and main.state == "play"); await wait.call(1.0); net.join("127.0.0.1:%d" % Net.PORT); ok.call("can join again", await until(func(): return net.on, 15.0)); net.leave(); await wait.call(1.0)
	ProjectSettings.set_setting("application/config/version", "0.1"); net.join("127.0.0.1"); await until(func(): return net.joining <= 0.0 and net.note != "Connecting...", 15.0); ok.call("wrong version is turned away with a reason", not net.on and "version" in net.note, net.note); get_tree().quit()

## Bumping, towing and rescues, with two players: -- --crew=host and -- --crew=ADDRESS   Steps are kept in time by the host's clock (its hour).
func crewtest() -> void:
	var is_host := arg("crew") == "host"; var ok := func(nm: String, good: bool, note := "") -> void: print("%s: CHECK %s %s  %s" % ["Host" if is_host else "Ben", "ok  " if good else "FAIL", nm, note])
	var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
	var net: Net = main.net; var t: Truck = main.truck; main.settings.name = "Sam" if is_host else "Ben"; active = true
	var spot := func(x: float, z: float, yaw: float, up := Vector3.UP) -> void: t.throttle = 0.0; t.brake = 0.0; t.handbrake = false; t.place(Vector3(x, main.world.height(x, z) + 0.85, z), yaw, up)
	var idle := func() -> void: t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.winching = false; t.handbrake = false
	if arg("truck") != "": main.save.truck = arg("truck")
	if is_host: main.save.up = {main.save.truck: {"winch": 1}}
	main.respawn_truck(true)
	if is_host: main.menu._host()
	else: main.menu._go(); net.join(arg("crew"))
	await until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 40.0); var g: Truck = net.ghosts.values()[0]
	ok.call("spawning on top of each other is calm", Vector2(t.linear_velocity.x, t.linear_velocity.z).length() < 1.0); await wait.call(2.0)
	var sync := func(n_: int) -> void:      # both reach the same step before going on
		_step = n_; idle.call(); net.rpc("_test_step", n_); await until(func(): return net.test_step >= n_, 60.0); await wait.call(0.3)
	var X := 60.0; var Z := -118.0
	# 1: a push
	await sync.call(1); spot.call(X - (9.0 if is_host else 0.0), Z, -PI * 0.5); await wait.call(2.5); var p0 := t.global_position; var worst := 0.0; var fast := 0.0; var d0 := t.damage
	if is_host: t.throttle = 0.35
	var end := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame; fast = maxf(fast, t.linear_velocity.length())
		for a in Crew.boxes(t):
			for b in Crew.boxes(g): var o := Crew.overlap(t.global_transform, a, g.global_transform, b); if o.size() > 0: worst = maxf(worst, o[1])
	ok.call("pushing moves the other truck", t.global_position.distance_to(p0) > 4.0, "%.1f m, deepest overlap %.2f m, top speed %.1f" % [t.global_position.distance_to(p0), worst, fast]); ok.call("a push does not shove them inside each other", worst < 0.6 and fast < 9.0)
	# 2: a crash
	await sync.call(2); spot.call(X - (22.0 if is_host else 0.0), Z, -PI * 0.5 if is_host else 0.0); await wait.call(2.5); d0 = t.damage; worst = 0.0; fast = 0.0
	if is_host: t.linear_velocity = Vector3(10, 0, 0); t.throttle = 0.6
	end = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		if is_host and Time.get_ticks_msec() > end - 3000: t.throttle = 0.0
		fast = maxf(fast, t.linear_velocity.length())
		for a in Crew.boxes(t):
			for b in Crew.boxes(g): var o := Crew.overlap(t.global_transform, a, g.global_transform, b); if o.size() > 0: worst = maxf(worst, o[1])
	ok.call("a 22 mph T-bone hurts", t.damage > d0 + 0.02, "damage +%.2f, deepest overlap %.2f m" % [t.damage - d0, worst]); ok.call("and nobody goes flying", fast < 14.0 and t.global_position.y < main.world.height(t.global_position.x, t.global_position.z) + 2.5, "top speed %.1f" % fast)
	# 3: tow strap
	await sync.call(3); spot.call(X + (0.0 if is_host else -9.0), Z, -PI * 0.5); await wait.call(2.5); p0 = t.global_position
	if is_host: t.up = {}; ok.call("strap hooks on without a winch", net.crew.hook(t) and not net.crew.reel); await wait.call(0.5); t.throttle = 0.4
	await wait.call(7.0); ok.call("towing works", t.global_position.distance_to(p0) > 6.0, "%.1f m, still %.1f m apart, pull %.0f" % [t.global_position.distance_to(p0), t.global_position.distance_to(g.global_position), net.crew.pull if is_host else g.rope_pull]); ok.call("stay close while towing", t.global_position.distance_to(g.global_position) < 14.0)
	if not is_host: ok.call("told who is pulling", "rope on you" in net.crew.line(t), net.crew.line(t))
	if is_host: net.crew.let_go(t)
	# 4: rescue a rolled truck, on its side and on its roof, by winch and by strap
	for c in [[4, PI * 0.5, true], [5, PI, true], [6, -PI * 0.5, false], [7, PI, false]]:
		await sync.call(c[0])
		if is_host: t.up = {"winch": 1} if c[2] else {}; spot.call(X - 10.0, Z, -PI * 0.5 if c[2] else PI * 0.5)
		else: t.place(Vector3(X, main.world.height(X, Z) + 1.4, Z), 0.0); t.move_to = Transform3D(Basis(Vector3.BACK, c[1]), t.global_position)
		await wait.call(4.0); var nm: String = "%s, %s" % ["on the roof" if c[0] in [5, 7] else "on the side", "winch" if c[2] else "strap"]
		if not is_host: ok.call("stays rolled over: " + nm, Crew.rolled(t), "up %.2f" % t.global_basis.y.y)
		else:
			ok.call("hooks the rolled friend: " + nm, net.crew.hook(t) and net.crew.reel == c[2])
			if c[2]: t.winching = true
			else: t.throttle = 0.55
		await until(func(): return (g if is_host else t).global_basis.y.y > 0.8, 14.0)
		if is_host: idle.call(); net.crew.let_go(t)
		await wait.call(3.0)
		if not is_host: ok.call("back on the wheels: " + nm, t.global_basis.y.y > 0.85, "up %.2f" % t.global_basis.y.y)
	await sync.call(8); print("%s message trip %s ms" % [main.settings.name, net.trip]); await wait.call(1.5); net.leave(); get_tree().quit()
var _step := 0

## Repairs and fuel. Alone: -- --fix=solo   With two players: -- --fix=host and -- --fix=ADDRESS
func fixtest() -> void:
	var is_host := arg("fix") == "host"; var ok := func(nm: String, good: bool, note := "") -> void: print("%s: CHECK %s %s  %s" % [main.settings.name, "ok  " if good else "FAIL", nm, note])
	var wait := func(secs: float) -> void:
		for k in int(secs * 120): await get_tree().physics_frame
	var hold := func(fix: bool, secs: float) -> void:
		for k in int(secs * 120): main.upkeep.step(1.0 / 120, fix, not fix); await get_tree().physics_frame
		main.upkeep.step(0.0, false, false)
	var net: Net = main.net; var t: Truck = main.truck; var up: Upkeep = main.upkeep; active = true
	var spot := func(x: float, z: float) -> void: t.place(Vector3(x, main.world.height(x, z) + 0.9, z), 0.0)
	if arg("fix") == "solo":
		main.settings.name = "Solo"; main.new_game(); main.menu._go(); spot.call(60, -118); await wait.call(2.0)
		ok.call("new game has a full tank, a kit and a can", t.fuel > 0.99 and main.save.kits == 1 and main.save.cans == 1, "fuel %.3f kits %s cans %s" % [t.fuel, main.save.kits, main.save.cans])
		t.damage = 1.0; ok.call("a wrecked truck is dead", t.dead() and "dead" in up.line(), up.line()); t.throttle = 1.0; await wait.call(2.0); ok.call("and does not drive", t.linear_velocity.length() < 0.6, "%.2f" % t.linear_velocity.length()); t.throttle = 0.0; await wait.call(1.0)
		await hold.call(true, 2.0); ok.call("letting go early does nothing", t.dead() and main.save.kits == 1); await hold.call(true, 4.5); ok.call("a kit brings it back", absf(t.damage - 0.5) < 0.01 and main.save.kits == 0, "damage %.2f" % t.damage)
		await hold.call(true, 4.5); ok.call("no kits, no repair", absf(t.damage - 0.5) < 0.01); t.throttle = 0.6; await wait.call(2.0); ok.call("it drives again", t.linear_velocity.length() > 1.5); t.throttle = 0.0; t.handbrake = true; await wait.call(3.0); t.handbrake = false
		var f0 := t.fuel; t.fuel = 0.0; ok.call("out of fuel stalls it", t.stalled() and "Out of fuel" in up.line(), up.line()); await hold.call(false, 3.5); ok.call("a can gets it going", absf(t.fuel - 0.4) < 0.01 and main.save.cans == 0 and not t.stalled(), "fuel %.3f cans %s job %s" % [t.fuel, main.save.cans, up.job])
		main.settings.fuel = false; t.fuel = 0.0; ok.call("switching fuel off means no stalling", not t.stalled()); main.settings.fuel = true
		var pp := up.pump(); t.place(Vector3(pp.x + 3.5, main.world.height(pp.x + 3.5, pp.z) + 0.9, pp.z), 0.0); await wait.call(2.0); var m0: int = main.save.money; ok.call("the pump offers to fill up", "pump" in up.line() or "fill up" in up.line(), up.line()); await hold.call(false, 3.0); ok.call("the pump fills the tank for money", t.fuel > 0.99 and main.save.money == m0 - 40, "-$%d" % (m0 - main.save.money))
		active = false; t.fuel = 0.63; main.save.owned.append("homesteader"); main.save.truck = "homesteader"; main.respawn_truck(true); ok.call("another truck has its own tank", t.fuel == 1.0); main.save.truck = "ridgeback"; main.respawn_truck(true); ok.call("and the first one keeps its level", absf(t.fuel - 0.63) < 0.001); main.store(); t.fuel = 0.1; main._load(); main._tank(); ok.call("fuel is saved", absf(t.fuel - 0.63) < 0.001)
		main.save.money = 1000; main.save.kits = 0; main.menu.show_garage(); GaragePage.part = 3; main.menu.show_garage(); for b in main.menu._buttons():
			if b.text.begins_with("Repair kit"): b.pressed.emit(); break
		ok.call("kits can be bought", main.save.kits == 1 and main.save.money == 850); main.menu.back()
		t.flooded = true; spot.call(60, -118); t.flooded = true; await wait.call(6.0); ok.call("a flooded engine dries out on land", not t.flooded); get_tree().quit(); return
	main.settings.name = "Sam" if is_host else "Ben"
	if is_host: main.menu._host()
	else: main.menu._go(); net.join(arg("fix"))
	await until(func(): return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 40.0); var g: Truck = net.ghosts.values()[0]; var id: int = net.ghosts.keys()[0]
	spot.call(60.0 if is_host else 64.5, -118); await wait.call(3.0)
	if is_host:
		await until(func(): return g.dead(), 20.0); ok.call("sees that Ben broke down", "broken down" in net.trouble(g)); ok.call("is told how to help", "patch up Ben" in up.line(), up.line()); await hold.call(true, 4.6); ok.call("spent a kit", main.save.kits == 0)
		await until(func(): return g.fuel < 0.01, 20.0); await wait.call(0.5); ok.call("is told Ben needs fuel", "give Ben fuel" in up.line(), up.line()); await hold.call(false, 3.5); ok.call("spent a can", main.save.cans == 0)
		main.settings.fuel = false; net.set_hour(9.0); await wait.call(2.0); net.leave()
	else:
		t.damage = 1.0; ok.call("help arrives", await until(func(): return t.damage < 0.6, 25.0), "damage %.2f" % t.damage); await wait.call(1.0); t.fuel = 0.0; ok.call("fuel arrives", await until(func(): return t.fuel > 0.3, 25.0), "fuel %.2f" % t.fuel); ok.call("host can switch fuel off for everyone", await until(func(): return not up.fuel_on(), 10.0))
	await wait.call(1.0); get_tree().quit()

## The updater, against a pretend GitHub (see tools/update_test.py): -- --update=good|bad|same|down|stall|wrong --update-test=ADDRESS
func updatetest() -> void:
	var ok := func(nm: String, good: bool, note := "") -> void: print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
	var u: Updater = main.updater; var exe := u.game_file(); FileAccess.open(exe, FileAccess.WRITE).store_string("old game"); var kind := arg("update")
	ok.call("version order", Updater.newer("v0.10", "0.9") and Updater.newer("1.0", "0.99") and not Updater.newer("v0.8", "0.8") and not Updater.newer("0.7.9", "0.8") and Updater.newer("0.8.1", "0.8"))
	var found := await until(func(): return u.state == "found", 6.0); ok.call("notices what it should: " + kind, found == (kind in ["good", "bad", "stall", "wrong"]), u.version)
	if not found: get_tree().quit(); return
	var offer: Array = main.menu._buttons().filter(func(b): return b.text.begins_with("Get version")); ok.call("title offers it", offer.size() == 1); u.patience = 3.0; offer[0].pressed.emit()
	if kind in ["bad", "stall", "wrong"]: ok.call({"bad": "a damaged download is refused", "stall": "a download that stands still ends", "wrong": "a file that is no program is refused"}[kind], await until(func(): return u.state == "failed", 20.0) and FileAccess.get_file_as_string(exe) == "old game" and not FileAccess.file_exists("user://update.zip") and not FileAccess.file_exists(exe + ".new"), u.note); get_tree().quit(); return
	await until(func(): return u.state in ["ready", "failed"], 20.0); ok.call("new file is in place, old one kept", FileAccess.get_file_as_string(exe).begins_with("MZ new game") and FileAccess.get_file_as_string(exe + ".old") == "old game", u.note)
	get_tree().quit()
func _hudpics(dir: String) -> void:
	for q in [[0, false, 0.0, ""], [1, true, 0.0, "tip"], [2, true, 1.7, "tip"], [9, false, 0.0, ""]]:
		var t: Truck = main.truck
		if q[0] == 9: main.menu.show_sound()
		else: t.mode = q[0]; t.locked = q[1]; t.crawl = q[2]; t.steer_now = 0.3
		if q[3] != "": main.hud.tip("4L: low range", "Your pedal sets a slow, steady speed, and the engine holds you back downhill. Shift is slower, Ctrl is full power.")
		for k in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dir + "/hud%d.png" % q[0])
	get_tree().quit()
## Lets the loose tires fall into the pits once and writes down how they came to lie. Run it after tools/obstacles.py: -- --settle
func _settle() -> void:
	main.menu._go(); active = true; main.jobs.quiet = true; set_physics_process(false); var o: Obstacles = main.obstacles; o.set_physics_process(false); var pile: Array = o.data.loose; var out := []
	for i in pile.size(): var l: DownedLog = o.logs[Obstacles.LOOSE + i]; l.position.y += 0.25 + 0.02 * (i % 12); l.freeze = false; l.linear_damp = 0.4; l.angular_damp = 1.5
	for k in 120 * 14:
		await get_tree().physics_frame
		if k > 120 * 11: for i in pile.size(): var l: DownedLog = o.logs[Obstacles.LOOSE + i]; l.linear_damp = 8.0; l.angular_damp = 8.0
	var moving := 0; var lost := 0
	for i in pile.size():
		var l: DownedLog = o.logs[Obstacles.LOOSE + i]; var p := l.global_position; var q := (l.global_basis * Basis(Vector3.UP, PI * 0.5)).get_rotation_quaternion(); moving += int(l.linear_velocity.length() > 0.05)
		if p.distance_to(Vector3(pile[i][1], pile[i][2], pile[i][3])) > 4.0 or p.y < main.world.height(p.x, p.z) - 0.1: lost += 1; continue
		out.append([pile[i][0], snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001), snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)])
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json")); d.loose = out; var f := FileAccess.open("res://data/obstacles.json", FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	print("SETTLED %d tires, %d still moving, %d left out" % [out.size(), moving, lost]); get_tree().quit()
