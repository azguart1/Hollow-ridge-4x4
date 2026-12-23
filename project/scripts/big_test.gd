class_name BigTest
extends Node
## The big map: -- --bigmap drives over it and measures. -- --bigmap=FOLDER (without --headless) saves pictures there.
## --map=FOLDER takes another map folder, --only=NAME one picture.
var main
var bot: TestDriver
var bad := 0
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func ticks(k: int) -> void:
	for i in k: await get_tree().physics_frame
func frames(k: int) -> void:
	for i in k: await get_tree().process_frame
func mb(v: float) -> int: return roundi(v / 1048576.0)
func run(dir: String) -> void:
	var w: BigWorld = main.world if main.world is BigWorld else null
	if w == null: print("CHECK FAIL no big map"); print("BIGMAP TEST DONE 1 bad"); get_tree().quit(1); return
	main.menu._go(); bot.active = true; await frames(3)
	if dir != "1": await pictures(w, dir); get_tree().quit(); return
	var all := 0.0
	for k in w.took: all += w.took[k]
	print("load, ms: ", w.took); print("map %d x %d m, %d drawn tiles, %d with water" % [roundi(w.half * 2), roundi(w.half * 2), w._tiles.size(), w.info.water_tiles.size()])
	ok("loads in under 6 seconds", all < 6000.0, "%.1f s, everything up to here %.1f s" % [all / 1000.0, Time.get_ticks_msec() / 1000.0])
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC); print("memory %d MB, objects %d, nodes %d" % [mb(mem), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	# the solid ground and the numbers agree
	var t: Truck = main.truck; var off := 0.0; var missed := 0; var space := w.get_world_3d().direct_space_state; w.worst = 0.0
	for r in w.info.regions:
		main.look.jump(r.at[0], r.at[1]); await ticks(3); var p := t.global_position
		for k in 40:
			var x := p.x + randf_range(-60, 60); var z := p.z + randf_range(-60, 60); var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1500, z), Vector3(x, -200, z), 1); var hit := space.intersect_ray(q)
			if hit.is_empty(): missed += 1
			elif hit.collider.get_child(0).shape is HeightMapShape3D: off = maxf(off, absf(hit.position.y - w.height(x, z)))
	ok("solid ground everywhere around the truck", missed == 0, "%d rays fell through" % missed); ok("solid ground is where the picture is", off < 1.2, "at most %.2f m apart, on cliffs" % off)
	# stand and drive in every region
	var slow := []; var worst := 0.0; var worst_at := ""; var frame := 0.0
	for r in w.info.regions:
		main.look.jump(r.at[0], r.at[1]); await ticks(150); var a := t.global_position; var stood := a.y - w.height(a.x, a.z)
		if stood < 0.1 or stood > 2.5 or t.global_basis.y.y < 0.6: ok("stands in " + r.name, false, "%.2f m above the ground, up %.2f" % [stood, t.global_basis.y.y])
		t.mode = 1; w.worst = 0.0; var far := 0.0; var way := 0.0
		for k in 24:      # the best of these ways out, five seconds
			var d := Vector3(cos(k * TAU / 24), 0, sin(k * TAU / 24)); var s := 0.0
			for m in range(4, 60, 4):
				var y := w.height(a.x + d.x * m, a.z + d.z * m); s += absf(y - w.height(a.x + d.x * (m - 4), a.z + d.z * (m - 4))) + w.water_depth(Vector3(a.x + d.x * m, y, a.z + d.z * m)) * 5.0
				for q in w.trees_in(a.x + d.x * m - 4, a.z + d.z * m - 4, 8): if Vector2(q[0] - a.x - d.x * m, q[2] - a.z - d.z * m).length() < 3.2: s += 8.0
			if k == 0 or s < far: far = s; way = atan2(-d.x, -d.z)
		t.place(a + Vector3.UP * 0.4, way, w.normal(a.x, a.z)); await ticks(20); t.handbrake = false; t.throttle = 1.0; await ticks(600); t.throttle = 0.0
		var gone := Vector2(t.global_position.x - a.x, t.global_position.z - a.z).length(); slow.append("%s %d m" % [r.name, roundi(gone)]); frame = maxf(frame, w.worst)
		if gone < 12.0: ok("drives in " + r.name, false, "only %.1f m" % gone)
	ok("stands and drives in all %d regions" % w.info.regions.size(), bad == 0, ", ".join(slow))
	# a fast flight over the whole map: the hardest thing for our own code
	main.look.toggle(); w.worst = 0.0; w.slowest.clear(); var steps := 0; var sum := 0.0; var pts := [[-2500, -2500], [2500, -2500], [2500, -900], [-2500, -900], [-2500, 900], [2500, 900], [2500, 2500], [-2500, 2300]]
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var many := int(a.distance_to(b) / 1.5)
		for k in many: var c := a.lerp(b, float(k) / many); main.cam.global_position = Vector3(c.x, w.height(c.x, c.y) + 25.0, c.y); await get_tree().process_frame; steps += 1; sum += w.worst; worst = maxf(worst, w.worst); w.worst = 0.0
	print("slowest parts, ms: ", w.slowest)
	print("own code, driving: worst %.1f ms.  Flying 25 km at 90 m/s: worst %.1f ms, average %.2f ms over %d frames" % [frame, worst, sum / steps, steps])
	ok("our own code never holds a frame up for long", maxf(frame, worst) < 25.0, "worst %.1f ms" % maxf(frame, worst))
	main.look.toggle(); await ticks(60); var now := Performance.get_monitor(Performance.MEMORY_STATIC); print("memory after the tour %d MB, nodes %d" % [mb(now), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]); ok("memory stays level", now - mem < 150.0 * 1048576.0, "%+d MB" % mb(now - mem))
	# water
	var deep := 0.0; var fords := 0
	for f in w.info.fords:
		var most := 0.0
		for dx in range(-12, 13, 2):
			for dz in range(-12, 13, 2): var y := w.height(f.at[0] + dx, f.at[1] + dz); most = maxf(most, w.water_depth(Vector3(f.at[0] + dx, y, f.at[1] + dz)))
		if w.water_depth(Vector3(f.at[0], w.height(f.at[0], f.at[1]), f.at[1])) > 0.05: fords += 1
		deep = maxf(deep, w.water_depth(Vector3(f.at[0], w.height(f.at[0], f.at[1]), f.at[1])))
	ok("fords are wet and shallow", fords >= w.info.fords.size() * 0.8 and deep < 0.75, "%d of %d, deepest %.2f m in the middle" % [fords, w.info.fords.size(), deep]); var lake: Dictionary = w.info.lakes[-1]; ok("the lake is deep", w.water_depth(Vector3(lake.label[0], w.height(lake.label[0], lake.label[1]), lake.label[1])) > 5.0)
	ok("no trail, job or rock is left over from the other map", main.world.data.trails.is_empty() and main.jobs.board.is_empty() and main.obstacles.data.rocks.is_empty())
	print("BIGMAP TEST DONE %d bad" % bad); get_tree().quit(1 if bad else 0)

## name: [look from x, z, metres above the ground, look at x, z, metres above the ground there, hour]. Truck views stand behind the truck.
const VIEWS := {
	"1_home_valley": [-420, 700, 60, 250, -900, 40, 9.0], "2_granite_lake": [-1150, -1250, 40, -1650, -1800, 0, 10.0], "3_red_rock_canyon": [1290, 560, 75, 1650, 200, 0, 15.5], "4_north_ridge": [900, -2750, 45, 1300, -1950, 60, 9.0],
	"5_sand_hills": [1750, 1950, 14, 2350, 2150, 5, 17.0], "6_hollows": [-1500, 1000, 120, -2300, 1750, 0, 9.5], "7_swamp": [560, 1900, 9, 330, 2190, 0, 8.0], "8_gravel_bar_creek": [-470, 1130, 16, -330, 1330, 0, 10.0], "9_mirror_lake": [-1750, -230, 45, -2150, -400, 20, 9.0], "a_quarry": [640, 1330, 30, 640, 980, 0, 11.0], "b_mesa": [2700, -500, 60, 1900, -900, 20, 17.0], "c_big_lake": [-900, 2200, 50, 200, 2300, 0, 9.0]}
const TRUCKS := {"t1_town": [-420, 170, 1.0, 9.5], "t2_slickrock": [1500, -300, 2.2, 16.0], "t3_ford": [-60, -60, 0.6, 10.0], "t4_meadow": [600, -2480, 1.8, 9.5]}
func pictures(w: BigWorld, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); main.hud.visible = false; main.hud.set_process(false); main.look.flying = true
	for k in VIEWS:
		if bot.arg("only") != "" and not k.contains(bot.arg("only")): continue
		var v: Array = VIEWS[k]; main.hour = v[6]; var a := Vector3(v[0], w.height(v[0], v[1]) + v[2], v[1]); main.cam.global_position = a; main.cam.look_at(Vector3(v[3], w.height(v[3], v[4]) + v[5], v[4])); w.settle(a); await _snap(dir + "/" + k + ".png")
	main.look.flying = false
	for k in TRUCKS:
		if bot.arg("only") != "" and not k.contains(bot.arg("only")): continue
		var v: Array = TRUCKS[k]; main.hour = v[3]; main.look.jump(v[0], v[1]); main.truck.place(main.truck.global_position + Vector3.UP * 0.2, v[2], w.normal(v[0], v[1])); main.cam_pos = main.truck.global_position + main.truck.global_basis.z * 8.0 + Vector3.UP * 3.0; await ticks(90); main.truck.throttle = 0.5; await ticks(60); main.truck.throttle = 0.0; w.settle(main.cam.global_position); await _snap(dir + "/" + k + ".png")
	print("PICTURES DONE, worst own code %.1f ms, memory %d MB, video %d MB, drawn %d triangles" % [w.worst, mb(Performance.get_monitor(Performance.MEMORY_STATIC)), mb(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
func _snap(f: String) -> void:
	main.hud.visible = false; await frames(4); await RenderingServer.frame_post_draw; main.get_viewport().get_texture().get_image().save_png(f); print("saved ", f)
