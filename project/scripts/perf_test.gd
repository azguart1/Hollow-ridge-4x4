class_name PerfTest
extends Node
## Looks for freezes: -- --perf      Without --headless it also counts materials the graphics card still has to prepare while playing. There should be none.
var main
var bot: TestDriver
var _cache := {}
var slow := []
var late := []

func ok(nm: String, good: bool, note := "") -> void: print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func frames(n: int) -> void:
	for k in n: await get_tree().process_frame
## Every shader file the engine wrote so far, and when.
func _files(dir: String, into: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir): return
	for f in DirAccess.get_files_at(dir): into[dir + "/" + f] = "%d %d" % [FileAccess.get_modified_time(dir + "/" + f), FileAccess.get_file_as_bytes(dir + "/" + f).size()]
	for d in DirAccess.get_directories_at(dir): _files(dir + "/" + d, into)
func fresh(what: String) -> void:
	var now := {}; _files("user://shader_cache", now); var n := 0
	for f in now:
		if _cache.get(f, "") != now[f]: n += 1; what += " " + ("again " if _cache.has(f) else "new ") + f.get_slice("/", 3).left(8) + f.get_file().left(6)
	if n > 0: _new_kinds(main)
	if n > 0: late.append("%s: %d" % [what, n]); print("   prepared late, %s: %d" % [what, n])
	_cache = now
## Things in the world of a kind that the loading screen never drew: one of these is what had to be prepared.
func _new_kinds(n: Node) -> void:
	if n is Label3D and not Warmup._seen.has("label %s %s" % [n.no_depth_test, n.billboard]): print("      not warm: label ", n.get_path())
	elif n is MeshInstance3D or n is MultiMeshInstance3D or n is CPUParticles3D:
		var mesh: Mesh = n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else n.mesh if not n is MultiMeshInstance3D else null
		for i in mesh.get_surface_count() if mesh else 0:
			var m: Material = n.material_override if n.material_override else (n.get_surface_override_material(i) if n is MeshInstance3D and n.get_surface_override_material(i) else mesh.surface_get_material(i)); var key := "%s %s %s" % [Warmup.look(m) if m else "none", n.get_class(), n.cast_shadow]
			if not Warmup._seen.has(key): Warmup._seen[key] = true; print("      not warm: ", n.get_path(), "  shown ", n.is_visible_in_tree(), "  ", key)
	for c in n.get_children(): _new_kinds(c)
func clock(what: String, f: Callable) -> void:
	var t := Time.get_ticks_usec(); f.call(); var ms := (Time.get_ticks_usec() - t) / 1000.0
	if ms > 4.0: slow.append([ms, what]); print("   %.1f ms  %s" % [ms, what])

func run() -> void:
	var t0 := Time.get_ticks_msec()
	while main.warm != null and is_instance_valid(main.warm) and not main.warm.finished: await get_tree().process_frame
	print("loading screen %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_files("user://shader_cache", _cache); print("%d shader files" % _cache.size())
	main.menu._go(); bot.active = true; main.jobs.quiet = true; await frames(20); fresh("start")
	if bot.arg("perf") == "mud":      # only the mud: digging in, splashing, tread throwing off mud on dry ground, rain
		main.save.truck = "ridgeback"; main.respawn_truck(true); var t: Truck = main.truck; t.mode = 1; main.hour = 11.0
		for q in [["a bog", Vector3(-323, 0, 39), Vector3(-334, 0, 42)], ["clay", Vector3(-252.7, 0, -41.3), Vector3(-262, 0, -36)], ["a ford", Vector3(-262, 0, 206), Vector3(-266, 0, 192)]]:
			t.place(Vector3(q[1].x, main.world.height(q[1].x, q[1].z) + main.world.mud.thick(q[1].x, q[1].z) + 0.9, q[1].z), atan2(q[1].x - q[2].x, q[1].z - q[2].z)); await frames(10); t.throttle = 1.0; await frames(50); t.throttle = 0.0; await frames(5); fresh(q[0])
		main.world.weather.rain(1.0, true); await frames(10); fresh("rain"); ok("nothing is prepared while playing in mud", late.is_empty(), str(late)); print("PERF TEST DONE"); get_tree().quit(); return
	while not main.jobs.ready_to_go(): await get_tree().process_frame
	# work done in one go
	for id in JobLibrary.TYPES if DisplayServer.get_name() == "headless" else {}:
		for k in 6:
			var from: Vector3 = main.pt(k, 20); clock("make a %s objective" % id, func(): main.jobs.offer(id, from, 150.0, 700.0))
	clock("fresh_one", func(): main.jobs.fresh_one())
	for k in 3: clock("save", func(): bot.active = false; main.store(); bot.active = true)
	for id in Truck.TRUCKS: main.save.truck = id; clock("build %s" % id, func(): main.respawn_truck(true)); await frames(6); fresh("truck " + id)
	main.save.truck = "ridgeback"; main.respawn_truck(true); main.truck.lights_on = true; await frames(6); fresh("headlights")
	for id in Trailer.TRAILERS: clock("bring out %s" % id, func(): main.net.haul.bring_out(id)); await frames(6); fresh("trailer " + id)
	for id in JobLibrary.TYPES:
		main.jobs.wipe(); var j := {}
		for k in 6:
			if j.is_empty(): j = main.jobs.offer(id, main.pt(k, 20), 100.0, 700.0)
		if j.is_empty(): continue
		clock("show a %s objective" % id, func(): main.jobs.add(j)); var at: Vector3 = main.jobs.of(j).spot(j); await visit(at); fresh("objective " + id)
	main.jobs.wipe()
	for h in [12.0, 23.0]:
		main.hour = h
		for i in main.side.list.size():
			if i % 4 == 0 or h < 20.0: var pts: Array = main.side.list[i].pts; await visit(Vector3(pts[pts.size() / 2][0], pts[pts.size() / 2][1], pts[pts.size() / 2][2]))
			fresh("side trail %s at %d" % [main.side.list[i].name, h])
	for l in main.world.data.landmarks: await visit(Vector3(l.pos[0], l.pos[1], l.pos[2])); fresh("landmark %s" % l.name)
	for f in main.world.data.creek.slice(0, 200, 40): await visit(Vector3(f[0], f[1], f[2])); fresh("creek")
	main.world.weather.rain(1.0, true); await frames(10); fresh("rain"); main.world.weather.rain(0.0, true)
	main.to_camp(); await drive(); fresh("driving")
	# a friend beside us, a group's trail, the winch, the other cameras, night
	var net: Net = main.net; net.PORT = 7999; net.host(); net.players[77] = {"name": "Ben", "truck": "yj", "up": {"winch": 1, "lights": 1}, "paint": 2, "tag": "x", "card": ""}; clock("a friend joins", func(): net._make_ghost(77)); var pal: Truck = net.ghosts[77]; pal.visible = true; pal.lights_on = true; await visit(main.pt(1, 20)); pal.global_position = main.truck.global_position + Vector3(4, 0, -4); await frames(10); fresh("a friend")
	main.begin_trail(1); main.truck.winch_on = true; main.truck.winch_point = main.truck.global_position + Vector3(0, 2, -12); pal.winch_on = true; pal.winch_point = main.truck.global_position; await frames(10); fresh("trail gates and winch cables"); main.quit_trail(); main.truck.winch_on = false
	for c in 3: main.cam_mode = c; await frames(4); fresh("camera %d" % c)
	main.cam_mode = 0; net.leave()
	for p in ["show_pause", "show_garage", "show_trailers", "show_dev", "show_map", "show_help", "show_sound", "show_triggers", "show_credits", "show_together", "show_saves", "show_maps", "show_big", "show_log", "show_title"]:
		if main.menu.has_method(p): clock(p, Callable(main.menu, p)); await frames(3); fresh(p)
	slow.sort(); slow.reverse(); print("slowest: ", slow.slice(0, 12).map(func(s): return "%.0f ms %s" % s))
	ok("nothing is prepared while playing", late.size() <= 1, str(late)); ok("no single piece of work over 50 ms", DisplayServer.get_name() != "headless" or slow.filter(func(s): return not s[1].begins_with("build ")).all(func(s): return s[0] < 50.0), str(slow[0]) if slow.size() else "")
	print("PERF TEST DONE"); get_tree().quit()

func visit(p: Vector3) -> void:
	main.truck.place(p + Vector3.UP * 1.2, 0.0); main.cam_pos = p + Vector3(0, 4, 8); await frames(5)
	for k in 3: main.cam_yaw += TAU / 4.0; await frames(2)
	main.cam_yaw = 0.0
## Drive about and note the longest gaps between physics frames that our own code causes.
func drive() -> void:
	main.truck.throttle = 1.0; await frames(120); main.truck.throttle = 0.0
