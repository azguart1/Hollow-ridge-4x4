class_name WildTest
extends Node
## Rocks and logs that lie around on the big map: -- --wild=1 --wild_on=1 checks them. -- --wild=FOLDER --wild_on=1 --plants_on=all, with a window, takes a picture of every biome.
var main
var bot: TestDriver
var bad := 0
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func run(dir: String) -> void:
	main.menu._go(); bot.active = true; for k in 5: await get_tree().process_frame
	var w: BigWorld = main.world; var wild := w.wild
	if dir != "1": await pictures(dir); get_tree().quit(); return
	ok("they are on", wild != null and wild._can.size() == 8)
	var L := Wild.list(); var names: Array = StoneModel.data().rocks.map(func(s): return s.id) + StoneModel.data().logs.map(func(s): return s.id)
	ok("every name and biome in the list is known", (L.rocks.keys() + L.logs.keys()).all(func(n): return n in names) and (L.rocks.values() + L.logs.values()).all(func(v): return v.keys().all(func(b): return L.biomes.has(b))))
	var regions: Array = w.info.regions.map(func(r): return r.name); ok("every region belongs to a biome", regions.all(func(r): return wild._biome.has(r)), str(regions.filter(func(r): return not wild._biome.has(r))))
	var n := 0; var by := {}; var road := 0; var wet := 0; var t0 := Time.get_ticks_usec(); var squares := 0; var again := true
	for z in range(-44, 44, 4): for x in range(-44, 44, 4):
		squares += 1; var all := wild.cell(Vector2i(x, z)).duplicate(true); wild._cells.clear(); again = again and hash(all) == hash(wild.cell(Vector2i(x, z)))
		for o in all:
			n += 1; var p: Vector3 = o[2].origin; var b: String = ""
			for s in w.plant_spots(p.x, p.z): if wild._biome.has(s): b = wild._biome[s]; break
			by[b] = by.get(b, 0) + 1; if w.path_at(p) > 0.03: road += 1
			if w.water_depth(Vector3(p.x, w.height(p.x, p.z), p.z)) > 0.6: wet += 1
	var ms := (Time.get_ticks_usec() - t0) / 2000.0 / squares
	ok("they lie in every biome", by.size() == 8 and n > 800, "%d on %d squares, %s" % [n, squares, by]); ok("always at the same spots", again); ok("none on a road, none in deep water", road == 0 and wet == 0, "%d, %d" % [road, wet]); print("one square takes %.2f ms" % ms)
	# solid where it is drawn: a ray from above meets it
	var hits := 0; var tries := 0; var c := Vector2i(floori(-1720.0 / 64), floori(-1900.0 / 64))
	for z in range(-3, 4): for x in range(-3, 4):
		for o in wild.cell(c + Vector2i(x, z)):
			if o[0] or tries >= 24: continue
			tries += 1; var p: Vector3 = o[2].origin; w.hold(p); await get_tree().physics_frame; await get_tree().physics_frame
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 2.0, 1); var h: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty() and h.collider.get_meta("kind", "") == "rock" and h.position.y > w.height(p.x, p.z) - 0.02: hits += 1
	ok("what is drawn is solid", tries >= 10 and hits >= tries - 2, "%d of %d" % [hits, tries])      # a bowl or a gap in the middle may let one ray through
	wild._at = Vector3(1e9, 0, 0); for k in 400: wild.look_from(Vector3(-1720, w.height(-1720, -1900) + 3.0, -1900), 5000)
	var drawn := 0; for k in wild._draw: if wild._draw[k].visible: drawn += 1
	ok("few draw calls", drawn > 3 and drawn < 70, str(drawn))
	print("WILD TEST DONE %d bad" % bad); get_tree().quit(1 if bad else 0)
func pictures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); main.hud.visible = false; main.hud.set_process(false); var w: BigWorld = main.world; var cam := Camera3D.new(); cam.far = 7500; cam.near = 0.1; cam.fov = 62; main.add_child(cam); main.hour = 10.0
	var only := bot.arg("only")
	for b in Wild.list().biomes: for r in Wild.list().biomes[b].at:
		var mid := Vector2.ZERO; for q in w.info.regions: if q.name == r: mid = Vector2(q.at[0], q.at[1])
		if mid == Vector2.ZERO or only != "" and not b in only.split(","): continue
		# a bend in a dirt road where the most things stand close by
		var best := -1.0; var at := Vector3.ZERO; var way := Vector3.FORWARD
		for road in w.roads():
			for i in range(6, road.pts.size() - 6, 3):
				var p := Vector3(road.pts[i][0], 0, road.pts[i][2]); if Vector2(p.x, p.z).distance_to(mid) > 750.0 or w.region_at(p) != r: continue
				var many := 0.0
				if w.wild: for o in w.wild.cell(Vector2i(floori(p.x / 64), floori(p.z / 64))): var far: float = Vector2(o[2].origin.x - p.x, o[2].origin.z - p.z).length(); many += 1.0 if far < 30.0 else 0.2
				if many > best: best = many; at = p; way = Vector3(road.pts[i + 5][0] - p.x, 0, road.pts[i + 5][2] - p.z).normalized()
		if best < 0.0: print("no road in ", r); continue
		at.y = w.height(at.x, at.z); w.settle(at); var t: Truck = main.truck; t.freeze = true; t.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, w.normal(at.x, at.z))) * Basis.looking_at(way), at + Vector3.UP * 0.95)
		var stand := t.global_transform
		for k in 2:
			var side := way.rotated(Vector3.UP, 0.9 if k == 0 else -0.9); var eye := at - way * 8.5 - side * 1.0; eye.y = maxf(at.y, w.height(eye.x, eye.z)) + 3.4; cam.global_position = eye; cam.look_at(at + way * 8.0 + side * 5.0 + Vector3.UP * 0.4); cam.make_current()
			if w.wild: w.wild._at = Vector3(1e9, 0, 0); for q in 200: w.wild.look_from(eye, 5000)
			for f in 40: cam.make_current(); t.freeze = true; t.global_transform = stand; await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [dir, b, r.to_lower().replace(" ", "_"), k + 1])
