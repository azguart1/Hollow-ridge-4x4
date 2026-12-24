class_name CostTest
extends Node
## Measures what the game costs. It changes nothing in the game, it only counts:
##   -- --cost=drive          time of every script while driving a trail, or on the big map with --big.   --friend=host and --friend=ADDRESS: the same with two players
##   -- --cost=maps           time and memory of switching between the two maps, --times=N switches
##   -- --cost=solid          one number for everything solid on the map: it must stay the same when the way it is made changes
##   -- --cost=long           a long trip over the map, then: is anything left behind? With --big on the big map
##   -- --cost=parts          (not with --headless) which kinds of things those triangles are, and how long the card takes for them
##   -- --cost=fps            (not with --headless) real frame times while driving, as fast as the machine goes
##   -- --cost=draw           (not with --headless) triangles and draw calls from many places. =draw:FOLDER also saves the pictures
static var turn := 0             # goes up each time a map was loaded
static var t_asked := 0          # when the switch was asked for, in microseconds
static var cpu_asked := 0
static var first := {}
var main
var bot: TestDriver
var _nodes := {}                # node -> [has _process, has _physics_process]
var _sum := {}                  # script -> time of each frame, in microseconds
var _now := {}
var _on := false

func ok(nm: String, good: bool, note := "") -> void: print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func frames(n: int) -> void:
	for k in n: await get_tree().process_frame
## Work done by the processor for this thread, in microseconds. Other programs do not count. Linux only, else the clock.
static func cpu() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return Time.get_ticks_usec() if f == null else int(f.get_line().get_slice(" ", 0)) / 1000
func counts() -> Dictionary:
	var m := func(k): return int(Performance.get_monitor(k))
	return {"mb": m.call(Performance.MEMORY_STATIC) / 1048576, "objects": m.call(Performance.OBJECT_COUNT), "nodes": m.call(Performance.OBJECT_NODE_COUNT), "loose": m.call(Performance.OBJECT_ORPHAN_NODE_COUNT), "resources": m.call(Performance.OBJECT_RESOURCE_COUNT)}

func run() -> void:
	var what := bot.arg("cost"); var big := bot.arg("big") != ""; turn += 1
	if turn == 1:
		print("start to the title: %.2f s by the clock, %.2f s of work.  %s" % [Time.get_ticks_msec() / 1000.0, cpu() / 1e6, counts()])
		if big: _switch(BigWorld.MAP); return
	elif what != "maps": print("switch: %.2f s by the clock, %.2f s of work" % [(Time.get_ticks_usec() - t_asked) / 1e6, (cpu() - cpu_asked) / 1e6]); print("load, ms: ", main.world.took if main.world.bare else {})
	match what.get_slice(":", 0):
		"maps": await _maps()
		"drive": await _drive()
		"long": await _long()
		"solid": await _solid()
		"parts": await _parts()
		"fps": await _fps()
		"draw": await _draw(what.trim_prefix("draw").trim_prefix(":"))
func _switch(folder: String) -> void: t_asked = Time.get_ticks_usec(); cpu_asked = cpu(); main.change_map(folder)
func done() -> void: print("COST TEST DONE"); get_tree().quit()

# ---------- switching maps
func _maps() -> void:
	if turn > 1: print("switch %d to %s: %.2f s by the clock, %.2f s of work" % [turn - 1, "big" if main.world.bare else "normal", (Time.get_ticks_usec() - t_asked) / 1e6, (cpu() - cpu_asked) / 1e6]); print("   load, ms: ", main.world.took if main.world.bare else {})
	await frames(30); var c := counts(); print("   ", c); var k := "big" if main.world.bare else "normal"
	if turn == 3 or turn == 2: first[k] = c      # the first round fills the shelves, so it does not count
	if turn <= maxi(4, int(bot.arg("times"))): _switch("" if main.world.bare else BigWorld.MAP); return
	ok("nothing piles up when switching maps", c.nodes <= first[k].nodes + 20 and c.mb <= first[k].mb + 12 and c.loose <= first[k].loose + 5, "%s then, %s now" % [first[k], c]); done()

# ---------- scripts
## Takes every script's own turn over and calls it with a clock running.
func _take() -> void:
	for n in _nodes.keys(): if not is_instance_valid(n): _nodes.erase(n)
	for n in main.find_children("*", "", true, false) + [main]:
		if n == self or n == bot or n.get_script() == null: continue
		var p: bool = n.is_processing() and n.has_method("_process"); var q: bool = n.is_physics_processing() and n.has_method("_physics_process")
		if not p and not q: continue
		var o: Array = _nodes.get(n, [false, false]); _nodes[n] = [o[0] or p, o[1] or q]
		if p: n.set_process(false)
		if q: n.set_physics_process(false)
func _call(k: int, dt: float) -> void:
	for n in _nodes.keys():
		if not is_instance_valid(n) or not _nodes[n][k] or not n.can_process() or not n.is_inside_tree(): continue
		var s: Script = n.get_script(); var nm: String = (String(s.get_global_name()) if s.get_global_name() != &"" else s.resource_path.get_file()) + [" picture", " physics"][k]; var t := Time.get_ticks_usec()
		if k == 0: n._process(dt)
		else: n._physics_process(dt)
		_now[nm] = _now.get(nm, 0) + Time.get_ticks_usec() - t
func _physics_process(dt: float) -> void: if _on: _call(1, dt)
func _process(dt: float) -> void:
	if not _on: return
	_call(0, dt); _take()
	for k in _now:
		if not _sum.has(k): _sum[k] = PackedInt32Array()
		_sum[k].append(_now[k])
	_now = {}
func table(title: String, of: int) -> void:
	var rows := []; var all := 0.0
	for k in _sum: var a: PackedInt32Array = _sum[k]; a.sort(); var mid := a[a.size() / 2] * float(a.size()) / of; all += mid; rows.append([mid, "%7.0f us  worst %6d  %s%s" % [mid, a[-1], k, "" if a.size() > of * 0.9 else "  (in %d%% of the pictures)" % (100 * a.size() / of)]])
	rows.sort_custom(func(a, b): return a[0] > b[0]); print("%s: %.2f ms of script for each picture, two physics steps in it" % [title, all / 1000.0])
	for r in rows: if r[0] >= 1.0 or "worst  " not in r[1]: print("  ", r[1])
func _drive() -> void:
	main.menu._go(); main.jobs.quiet = true; var w: World = main.world; var fr := bot.arg("friend")
	if fr != "":
		main.settings.name = "Host" if fr == "host" else "Ben"
		if fr == "host": main.net.host()
		else: main.net.join(fr)
		for k in 3000: if main.net.ghosts.is_empty(): await get_tree().process_frame
		ok("a friend is here", main.net.ghosts.size() == 1)
	bot.active = true; main.hour = 11.0
	if w.bare:
		var r: Array = w.info.roads[0].pts if w.info.get("roads", []).size() > 0 and w.info.roads[0].has("pts") else []; var at := Vector2(w.info.start[0], w.info.start[1])
		if r.size() > 12: at = Vector2(r[8][0], r[8][-1])
		main.look.jump(at.x, at.y); main.truck.mode = 1
	else: bot.tr = 1; bot.i = 8; var a: Vector3 = main.rp(1, 6); var b: Vector3 = main.rp(1, 9); main.truck.place(a + Vector3.UP * 1.2, atan2(-(b.x - a.x), -(b.z - a.z))); main.begin_trail(1); bot.last = a; bot.set_physics_process(true)
	await frames(150); _take(); _on = true
	for part in ["driving", "standing still"]:
		_sum = {}; var n := 600
		for k in n:
			if part == "standing still" or w.bare: main.truck.throttle = 0.45 if part == "driving" else 0.0; main.truck.brake = 0.0; main.truck.steer_in = sin(k * 0.01) * 0.3
			await get_tree().process_frame
		table(part, n); bot.set_physics_process(false)
	var m = main; var t: Truck = main.truck      # and what is in the biggest of them
	for q in [["main _discover", m._discover], ["main _daylight", m._daylight], ["main weather dim", w.weather.dim.bind(m.sun, m.sky, m.env)], ["main _camera", m._camera.bind(0.016)], ["main _audio", m._audio.bind(0.016)], ["main _cable", m._cable], ["main _drive_input", m._drive_input], ["river push", func(): w.river.push(t, PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]))], ["water_depth", w.water_depth.bind(t.global_position)], ["ground_at", w.ground_at.bind(t.global_position)]]:
		var t0 := Time.get_ticks_usec()
		for k in 200: q[1].call()
		print("   %-20s %.1f us each" % [q[0], (Time.get_ticks_usec() - t0) / 200.0])
	_on = false
	if fr != "": main.net.leave(); await frames(20)
	done()

# ---------- is it still the same map to drive on?
func _solid() -> void:
	main.menu._go(); bot.active = true; main.jobs.quiet = true; var w: World = main.world; var r := RandomNumberGenerator.new(); r.seed = 7; var spots := []; await frames(5)
	if w.bare: for g in w.info.regions: spots.append(Vector3(g.at[0], 0, g.at[1]))
	else:
		for k in 300: var i := r.randi_range(0, w.trees.size() / 5 - 1) * 5; spots.append(Vector3(w.trees[i], 0, w.trees[i + 2]))
		for k in 300: var q: Array = main.obstacles.data.rocks[r.randi() % main.obstacles.data.rocks.size()]; spots.append(Vector3(q[1], 0, q[3]))
		for k in ["tires", "loose"]: for i in 150: var q: Array = main.obstacles.data[k][r.randi() % main.obstacles.data[k].size()]; spots.append(Vector3(q[1], 0, q[3]))
		for k in 200: var q: Dictionary = main.obstacles.data.fixed[r.randi() % main.obstacles.data.fixed.size()]; spots.append(Vector3(q.pos[0], 0, q.pos[2]))
	var all := []; var hit := {}; var space := w.get_world_3d().direct_space_state; var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1 | SoftTires.OUTER
	for s in spots:
		if w.bare: main.look.jump(s.x, s.z); await frames(2); s = main.truck.global_position; q.exclude = [main.truck.get_rid()]
		for k in 200 if w.bare else 12:
			var a := r.randf() * TAU; var far := 24.0 if w.bare else 1.6; var p: Vector3 = s + Vector3(cos(a), 0, sin(a)) * r.randf() * far; p.y = w.height(p.x, p.z)
			if k % 2: q.from = p + Vector3.UP * 6.0; q.to = p - Vector3.UP * 3.0
			else: q.from = p + Vector3(cos(a) * 5.0, 0.4 + r.randf(), sin(a) * 5.0); q.to = p + Vector3(-cos(a) * 5.0, 0.3, -sin(a) * 5.0)
			var h := space.intersect_ray(q)
			if h.is_empty(): all.append("none"); continue
			var kind := str(h.collider.get_meta("kind", "ground or tree")); hit[kind] = hit.get(kind, 0) + 1; all.append("%s %.3f %.3f %.3f %.3f" % [kind, h.position.x, h.position.y, h.position.z, h.normal.y])
	print("SOLID %d rays, number %d  %s" % [all.size(), hash(all), hit]); done()

# ---------- a long session
func _long() -> void:
	main.menu._go(); bot.active = true; main.jobs.quiet = true; var w: World = main.world; await frames(60); var was := {}; var stops := []
	if w.bare: for r in w.info.regions: stops.append(Vector3(r.at[0], 0, r.at[1]))
	else: for l in w.data.landmarks: stops.append(Vector3(l.pos[0], l.pos[1], l.pos[2]))
	for lap in 4:
		for s in stops:
			if w.bare: main.look.jump(s.x, s.z)
			else: main.truck.place(s + Vector3.UP * 1.5, 0.0); main.cam_pos = s
			main.truck.throttle = 1.0; main.truck.winching = false; await frames(90); main.truck.throttle = 0.0
			main.hour = fmod(main.hour + 1.3, 24.0)
		if not w.bare:
			for id in Truck.TRUCKS: main.save.truck = id; main.respawn_truck(true); await frames(4)
			main.save.truck = "ridgeback"; main.respawn_truck(true)
			for id in JobLibrary.TYPES: await _job(id, lap)
		for p in ["show_map", "show_pause", "show_garage", "show_together"]: if main.menu.has_method(p): main.menu.call(p); await frames(3); main.menu.back(); await frames(2)
		if w.bare: main.look.jump(stops[0].x, stops[0].z)
		else: main.to_camp()
		await frames(240); var c := counts(); print("after round %d: %s" % [lap + 1, c]); if lap == 1: was = c
	var now := counts(); ok("nothing is left behind on a long trip", now.nodes <= was.nodes + 30 and now.loose <= was.loose + 5 and now.mb <= was.mb + 10, "%s after two rounds, %s after four" % [was, now]); done()

# ---------- what is drawn
## [triangles, calls, triangles in the shadow, milliseconds of the processor, milliseconds of the card], the middle one of many pictures.
func _measure(n := 40) -> Array:
	var v := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(v, true); var c := []; var g := []
	for k in n + 10:
		await RenderingServer.frame_post_draw
		if k >= 10: c.append(RenderingServer.viewport_get_measured_render_time_cpu(v)); g.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
	c.sort(); g.sort(); var i := func(a, b): return RenderingServer.viewport_get_render_info(v, a, b)
	return [i.call(0, 1), i.call(0, 2), i.call(1, 1), c[n / 2], g[n / 2]]
func _free_run() -> void: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
func _parts() -> void:
	main.menu._go(); bot.active = true; main.jobs.quiet = true; var w: World = main.world; _free_run(); await frames(10); main.hour = 11.0
	for s in ([[-1, 3], [-1, 9]] if w.bare else [[3, 200], [0, 60]]):
		var p: Vector3 = Vector3(w.info.regions[s[1]].at[0], 0, w.info.regions[s[1]].at[1]) if w.bare else main.pt(s[0], s[1])
		if w.bare: main.look.jump(p.x, p.z)
		else: main.truck.place(p + Vector3.UP, 0.4)
		await frames(120); main.set_process(false); main.hud.visible = false; var all := await _measure(); print("place %s: %d triangles, %d calls, %d in the shadow, processor %.2f ms, card %.2f ms" % ([s] + all)); var kinds := {}
		for n in main.find_children("*", "GeometryInstance3D", true, false):
			if not n.visible: continue
			var m: Material = n.material_override; var k := "plain"
			if m is ShaderMaterial: k = m.shader.resource_path.get_file()
			elif m == null: k = "other " + str(main.get_path_to(n)).get_slice("/", 0).left(24)
			if n is MultiMeshInstance3D: k += " many %d" % (n.multimesh.mesh.get_faces().size() / 3)
			if not kinds.has(k): kinds[k] = []
			kinds[k].append(n)
		for k in kinds:
			for n in kinds[k]: n.visible = false
			var a := await _measure(16)
			if all[0] - a[0] > 3000 or all[2] - a[2] > 3000: print("   %-34s %7d seen %5d calls %8d shadow  card %.2f ms  (%d nodes)" % [k, all[0] - a[0], all[1] - a[1], all[2] - a[2], all[4] - a[4], kinds[k].size()])
			for n in kinds[k]: n.visible = true
		main.sun.shadow_enabled = false; var b := await _measure(); print("   without the sun's shadow: processor %.2f ms, card %.2f ms" % [b[3], b[4]]); main.sun.shadow_enabled = true
		var day := func(): main.hour += 0.0001; main._daylight()
		get_tree().process_frame.connect(day); b = await _measure(); print("   with the sky changing: processor %.2f ms, card %.2f ms" % [b[3], b[4]]); get_tree().process_frame.disconnect(day)
		main.hud.visible = true; b = await _measure(); print("   with the gauges: processor %.2f ms, card %.2f ms" % [b[3], b[4]]); main.set_process(true)
	done()
func _fps() -> void:
	main.menu._go(); bot.active = true; main.jobs.quiet = true; var w: World = main.world; _free_run(); main.hour = 11.0
	if w.bare: main.look.jump(w.info.start[0], w.info.start[1]); main.truck.mode = 1
	else: bot.tr = 1; bot.i = 8; var a: Vector3 = main.rp(1, 6); var b: Vector3 = main.rp(1, 9); main.truck.place(a + Vector3.UP * 1.2, atan2(-(b.x - a.x), -(b.z - a.z))); main.begin_trail(1); bot.last = a; bot.set_physics_process(true)
	await frames(200); var v := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(v, true); var t := []; var c := []; var g := []; var stop := Time.get_ticks_msec() + 30000; var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < stop:
		if w.bare: main.truck.throttle = 0.5; main.truck.steer_in = sin(Time.get_ticks_msec() * 0.0006) * 0.3
		await get_tree().process_frame; var now := Time.get_ticks_usec(); t.append((now - last) / 1000.0); last = now; c.append(RenderingServer.viewport_get_measured_render_time_cpu(v)); g.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
	for q in [t, c, g]: q.sort()
	var n := t.size(); print("%d pictures in 30 s. Each: middle %.2f ms, slowest hundredth over %.2f ms, slowest of all %.2f ms.  Drawing: processor %.2f ms, card %.2f ms" % [n, t[n / 2], t[n * 99 / 100], t[-1], c[n / 2], g[n / 2]]); done()
func _draw(dir: String) -> void:
	main.menu._go(); bot.active = true; main.jobs.quiet = true; var w: World = main.world; var spots := []; await frames(10)
	if w.bare: for r in w.info.regions: spots.append([r.name, Vector3(r.at[0], 0, r.at[1])])
	else:
		spots.append(["camp", Vector3(w.data.camp[0], 0, w.data.camp[2])])
		for t in w.data.trails.size(): var p: Vector3 = main.pt(t, w.data.trails[t].pts.size() / 2); spots.append([w.data.trails[t].name, p])
	main.set_process(false); main.hud.visible = false; main.hour = 11.0; main._daylight(); var all := []
	for s in spots:
		if bot.arg("only") != "" and bot.arg("only") != s[0]: continue
		var p: Vector3 = s[1]; p.y = w.height(p.x, p.z)
		if w.bare: main.look.jump(p.x, p.z); p = main.truck.global_position; p.y = w.height(p.x, p.z)
		else: main.truck.place(p + Vector3.UP, 0.0)
		for q in 2:      # behind the truck, and turned half round
			var from := p + Vector3(sin(q * PI + 0.4) * 8.0, 4.0, cos(q * PI + 0.4) * 8.0); from.y = maxf(from.y, w.height(from.x, from.z) + 2.0); main.cam.global_position = from; main.cam.look_at(p + Vector3.UP)
			if w.bare: w.settle(from)
			for k in 4: await RenderingServer.frame_post_draw
			var i := func(k): return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, k)
			var j := func(k): return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, k)
			var row := [i.call(1), i.call(2), j.call(1), j.call(2)]; all.append(row); print("%-24s %d  seen: %7d triangles %4d calls   shadow: %7d triangles %4d calls" % [s[0], q, row[0], row[1], row[2], row[3]])
			if dir != "": get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [dir, s[0].validate_filename().replace(" ", "_"), q])
	var mid := [0, 0, 0, 0]; for r in all: for k in 4: mid[k] += r[k] / all.size()
	print("average: seen %d triangles %d calls, shadow %d triangles %d calls.  Pictures and buffers on the card: %d MB" % (mid + [int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576])); done()
func _job(id: String, lap: int) -> void:
	var j: Dictionary = main.jobs.offer(id, main.pt(lap % 6, 20), 100.0, 700.0)
	if not j.is_empty(): main.jobs.add(j); await frames(8); main.jobs.wipe()
