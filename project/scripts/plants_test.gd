class_name PlantsTest
extends Node
## The tree and bush designs. -- --plants checks them (add --bigmap=1 for the big map, --plants_on=all with everything switched on).
## -- --bigmap=1 --plants=FOLDER, without --headless, takes a picture of each; --only=tree, bush or a name. With --plants_on=all --only=scene the forest and the desert.
var main
var bot: TestDriver
var bad := 0
var cam: Camera3D
var last: Image
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func frames(k: int) -> void:
	for i in k: await get_tree().process_frame
func run(dir: String) -> void:
	main.menu._go(); bot.active = true; await frames(3)
	if dir != "1": await pictures(dir); get_tree().quit(); return
	var L := Plants.list(); ok("25 trees and 25 bushes on the list", L.trees.size() == 25 and L.bushes.size() == 25, "%d and %d" % [L.trees.size(), L.bushes.size()])
	var regions := ["water", "snow", "first map"]
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://maps/bigcountry/map.json")).regions: regions.append(r.name)
	var seen := {}
	for group in ["trees", "bushes"]:
		var fat := []; var lost := []; var odd := []; var where := []; var t0 := Time.get_ticks_usec()
		for nm in L[group]:
			var row: Dictionary = L[group][nm]; var s := Plants.shape(nm); var far := Plants.shape(nm, 1); var most: int = Plants.TREE_MOST if group == "trees" else Plants.BUSH_MOST; var box := AABB(s._v[0], Vector3.ZERO) if s.tris() > 0 else AABB()
			for v in s._v: box = box.expand(v)
			for v in s._v + s._n: if not v.is_finite(): odd.append(nm + " has a broken corner"); break
			for v in s._n: if absf(v.length() - 1.0) > 0.01: odd.append(nm + " has a bad light direction"); break
			if s.tris() < 20 or box.position.y > 0.1: odd.append("%s starts at %.2f" % [nm, box.position.y])
			if s.tris() > most or far.tris() > (Plants.TREE_FAR if group == "trees" else most / 2): fat.append("%s %d/%d" % [nm, s.tris(), far.tris()])
			if group == "trees" and Plants.mesh(nm, 2).get_faces().size() / 3 > 20: fat.append(nm + " crowd")
			if Plants.shape(nm)._v != s._v: odd.append(nm + " is not the same twice")
			for p in row.at: if not p in regions: where.append("%s: %s" % [nm, p])
			for p in row.at: seen[p] = true
			if group == "trees": if row.trunk < 0.1 or row.trunk > 1.3 or not row["for"] in ["needles", "leaves", "any"]: where.append(nm + " trunk")
			var key := "%d %.2f %.2f" % [s.tris(), box.size.x, box.size.y]; if key in lost: odd.append(nm + " is a copy")
			lost.append(key); print("SHAPE %s %s %d %d %.1f %.1f" % [group, nm, s.tris(), far.tris(), box.end.y, maxf(box.size.x, box.size.z)])
		ok("every one of the %s can be built" % group, odd.is_empty(), "%s %.0f ms" % [odd, (Time.get_ticks_usec() - t0) / 1000.0]); ok("%s keep to their triangles" % group, fat.is_empty(), str(fat)); ok("%s have a place to grow" % group, where.is_empty(), str(where))
	ok("every region has something", regions.all(func(r): return seen.has(r)), str(regions.filter(func(r): return not seen.has(r))))
	var w: World = main.world; var on := bot.arg("plants_on") != ""; var row := [["a", {"at": ["x"], "share": 4.0, "for": "needles"}], ["b", {"at": ["x", "y"], "share": 2.0, "for": "any"}]]
	ok("shares are parts of ten", Plants.pick(row, ["x"], 0.39, 0) == 0 and Plants.pick(row, ["x"], 0.59, 0) == 1 and Plants.pick(row, ["x"], 0.61, 0) == -1 and Plants.pick(row, ["x"], 0.1, 1) == 1 and Plants.pick(row, ["y", "x"], 0.1, 0) == 1 and Plants.pick(row, ["z"], 0.1, 0) == -1)
	if on: ok("switched on for the test", w.plants.trees.size() + w.plants.bushes.size() > 0)
	else: ok("nothing is switched on, so the maps look as before", w.plants.trees.is_empty() and w.plants.bushes.is_empty() or L.trees.values().any(func(q): return q.use) or L.bushes.values().any(func(q): return q.use))
	# what stands on the map
	var count := {}; var n := 0; var off := 0; var kinds := {}; var fit := true
	if w is BigWorld:
		for r in w.info.regions:
			var here := {}
			for t in w.trees_in(r.at[0] - 250, r.at[1] - 250, 500): n += 1; var k: int = w.look_of(t); var nm: String = w.plants.trees[k][0] if k >= 0 else "old"; here[nm] = here.get(nm, 0) + 1; off += int(k < 0)
			var low := {}; var lists: Array = w.plants.bushes_in(w, r.at[0] - 100, r.at[1] - 100, 200, Vector3.ZERO)
			for i in lists.size(): if lists[i].size() > 0: low[w.plants.bushes[i][0]] = lists[i].size() / 12
			print("%s: %s | %s" % [r.name, here, low])
		var home: Array = w.trees_in(-1900, -520, 32); var body: StaticBody3D = w._solid_trees(Vector2i(-60, -17)); var all: Array = w.trees_in(-1920, -544, 32); ok("a solid trunk for every tree", (body.get_shape_owners().size() if body else 0) == all.size(), str(all.size()))
		for i in all.size(): fit = fit and absf(body.shape_owner_get_shape(body.get_shape_owners()[i], 0).radius - w.plants.trunk(w.look_of(all[i])) * snappedf(all[i][3], 0.1)) < 0.001
		ok("trunks are as thick as they look", fit)
	else:
		for i in range(0, w.trees.size(), 5): var k: int = w.tree_look(i); n += 1; off += int(k < 0); var nm: String = w.plants.trees[k][0] if k >= 0 else "old"; count[nm] = count.get(nm, 0) + 1
		print("first map: ", count); var c: Vector2i = w.tree_cells.keys()[0]; var drawn := 0; var bodies := 0
		for o in w.tree_nodes[c]:
			if o is MultiMeshInstance3D and o.visibility_range_begin == 0.0: drawn += o.multimesh.instance_count
			elif o is StaticBody3D: bodies += o.get_shape_owners().size()
		ok("every tree is drawn once and solid", drawn == bodies and drawn == w.tree_cells[c].size(), "%d %d %d" % [drawn, bodies, w.tree_cells[c].size()])
	ok("the trees that were there are still there", n > 1000 and (off < n if on else off == n), "%d, %d of them old ones" % [n, off])
	var wu := Warmup.new(); wu.main = main; wu._gather(main.world); var had := wu._seen.size(); var sm := Plants.samples(w); wu._gather(sm); print("materials warmed for the plants, new to the map: ", wu._seen.size() - had); var known := true
	for shadow in [0, 1]: known = known and wu._seen.has("res://shaders/tree.gdshader MultiMeshInstance3D %d" % shadow)
	ok("the loading screen warms all they use", known and wu._seen.has("res://shaders/leaf.gdshader MultiMeshInstance3D 0")); sm.free()
	for q in wu._show: q.free()
	wu.free(); print("PLANTS TEST DONE %d bad" % bad); get_tree().quit(1 if bad else 0)

# ---------- pictures
func pictures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); main.hud.visible = false; main.hud.set_process(false); main.look.toggle(); main.hour = 9.7; var w: BigWorld = main.world; var only := bot.arg("only"); cam = Camera3D.new(); cam.far = 7500; cam.near = 0.1; main.add_child(cam)
	if only == "scene": await scenes(w, dir); return
	var at := Vector3(60, 0, -420); var best := 1e9      # the flattest open spot in the valley
	for q in 900:
		var p := Vector3(-300 + (q % 30) * 25, 0, -760 + (q / 30) * 25); var y := w.height(p.x, p.z); var lean := 0.0
		for k in 8: lean += absf(w.height(p.x + cos(k * TAU / 8) * 9, p.z + sin(k * TAU / 8) * 9) - y)
		for t in w.trees_in(p.x - 24, p.z - 24, 48): lean += 3.0
		if w.surface_at(p) != 0 or w.path_at(p) > 0.0: lean += 9.0
		if lean < best: best = lean; at = Vector3(p.x, y, p.z)
	var home := Node3D.new(); home.position = at; main.add_child(home); w.settle(at); print("studio at ", at, " uneven ", best)
	for group in ["trees", "bushes"]:
		if only in ["trees", "bushes"] and only != group: continue
		var no := 0; var sheet := Image.create_empty(5400, 4200, false, Image.FORMAT_RGB8)
		for nm in Plants.list()[group]:
			no += 1; if not only in ["", "trees", "bushes"] and not nm in only.split(","): continue
			var s := Plants.shape(nm); var box := AABB(s._v[0], Vector3.ZERO)
			for v in s._v: box = box.expand(v)
			var kept := []; var put := func(p: Vector3, big: float, turn: float, lod := 0) -> void:
				var i := MultiMeshInstance3D.new(); i.multimesh = MultiMesh.new(); i.multimesh.transform_format = MultiMesh.TRANSFORM_3D; i.multimesh.mesh = Plants.mesh(nm, lod); i.multimesh.instance_count = 1; i.multimesh.set_instance_transform(0, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * big), Vector3.ZERO)); i.material_override = w.tree_mat; home.add_child(i)
				i.global_position = Vector3(at.x + p.x, w.height(at.x + p.x, at.z + p.z), at.z + p.z); kept.append(i)
			var truck: Truck = main.truck; var wide: float; var tall := box.end.y; var mid := Vector3.ZERO
			if group == "trees":
				var side := clampf(maxf(box.end.x, 1.0) * 0.55 + 3.4, 4.2, 6.6); put.call(Vector3.ZERO, 1.0, 0.0); truck.freeze = true; truck.global_position = Vector3(at.x + side, w.height(at.x + side, at.z + 2.2) + 0.86, at.z + 2.2); truck.global_basis = Basis(Vector3.UP, 1.15); var l := minf(box.position.x, -1.5); var e := maxf(box.end.x, side + 3.1); wide = e - l; mid.x = (l + e) * 0.5
			else:
				truck.global_position = at + Vector3(0, -40, 60); truck.freeze = true; var b := maxf(box.size.x, box.size.z); put.call(Vector3(0, 0, 0.3), 1.0, 0.4); put.call(Vector3(b * 0.72 + 0.12, 0, -b * 0.62), 0.8, 2.1); put.call(Vector3(-b * 0.55, 0, -b * 0.95), 0.7, 4.0)
				var post := _post(); home.add_child(post); post.global_position = Vector3(at.x - b * 0.6 - 0.45, w.height(at.x - b * 0.6 - 0.45, at.z), at.z); kept.append(post); wide = b * 1.75 + 1.1; mid.x = b * 0.08 - 0.12
			cam.fov = 32; var far := maxf(tall * 1.2, wide / 1.286 * 1.08) / (2.0 * tan(deg_to_rad(16.0))) + maxf(box.end.z, 0.0) * 0.6; var eye := at + Vector3(mid.x + far * 0.12, 0, far); eye.y = maxf(at.y + tall * 0.42 + far * (0.045 if group == "trees" else 0.2), w.height(eye.x, eye.z) + 1.0); cam.global_position = eye; cam.look_at(at + Vector3(mid.x, tall * 0.47, 0)); cam.make_current()
			for g in w._grass_at: if w._grass_at[g]: w._grass_at[g].visible = group == "trees"
			await snap("%s/%s_%02d_%s.png" % [dir, group, no, nm])
			if bot.arg("far") != "" and group == "trees":      # the same with the cheap one
				kept[0].multimesh.mesh = Plants.mesh(nm, 1); await snap("%s/far_%02d_%s.png" % [dir, no, nm]); kept[0].multimesh.mesh = Plants.mesh(nm, 2); await snap("%s/crowd_%02d_%s.png" % [dir, no, nm])
			last.convert(Image.FORMAT_RGB8); sheet.blit_rect(last, Rect2i(0, 0, 1080, 840), Vector2i((no - 1) % 5 * 1080, (no - 1) / 5 * 840))
			for k in kept: k.free()
		sheet.save_jpg("%s/all_%s.jpg" % [dir, group], 0.92)      # all of them in one file, to carry home
func _post() -> Node3D:      # as tall as a person, a white band every half metre
	var n := Node3D.new()
	for k in 4: var i := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.05; c.height = 0.5 if k < 3 else 0.3; c.radial_segments = 8; i.mesh = c; i.position.y = k * 0.5 + c.height * 0.5; i.material_override = TruckModel.mat(Color(0.75, 0.25, 0.12) if k % 2 == 0 else Color(0.9, 0.88, 0.82)); n.add_child(i)
	return n
func scenes(w: BigWorld, dir: String) -> void:
	for v in SCENES:
		var q: Array = SCENES[v]; main.look.jump(q[0], q[1]); main.look.toggle(); main.hour = q[5]; await frames(60); var t: Vector3 = main.truck.global_position; var a := t; var best := -1.0
		for k in 40:      # from where the truck can be seen, with no tree right in front
			var c: Vector3 = t + Vector3(cos(k * TAU / 40), 0, sin(k * TAU / 40)) * q[3]; var free: float = 9.0 - absf(wrapf(k * TAU / 40 - q[2], -PI, PI)) * 1.4 - absf(w.height(c.x, c.z) - t.y) * 0.5
			for o in w.trees_in(t.x - 22, t.z - 22, 44): var s := Geometry3D.get_closest_point_to_segment(Vector3(o[0], 0, o[2]), Vector3(c.x, 0, c.z), Vector3(t.x, 0, t.z)); free = minf(free, Vector2(s.x - o[0], s.z - o[2]).length())
			if free > best: best = free; a = c
		a.y = maxf(w.height(a.x, a.z), t.y - 1.0) + q[4]; cam.fov = 58; cam.global_position = a; cam.look_at(t + Vector3(0, 1.6 + q[6], 0)); cam.make_current(); w.settle(a); main.world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0)); await frames(5); await snap(dir + "/scene_" + v + ".png"); print("drawn %d triangles" % Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
## name: spot x, z, the way the camera stands from the truck, how far, how high, hour, look higher
const SCENES := {"forest": [-1900, -900, 0.9, 15, 3.4, 9.7, 2.0], "forest2": [-1150, 1500, 0.9, 15, 3.4, 9.7, 2], "desert": [1900, -700, 1.2, 13, 2.6, 9.7, 0.5], "desert2": [1560, 760, 0.6, 13, 2.8, 10, 0.5], "desert3": [2250, -900, 1.2, 13, 2.6, 9.7, 0.5], "desert4": [1700, -350, 1.2, 13, 2.6, 9.7, 0.5], "desert5": [1560, 260, 1.2, 13, 2.6, 9.7, 0.5], "desert6": [2280, -1080, 0.6, 13, 2.6, 9.7, 0.5], "swamp": [720, 2200, 1.0, 15, 2.8, 9.7, 1.5], "meadow": [650, -2500, 1.0, 16, 3.4, 9.7, 2], "river": [-60, -200, 1.0, 16, 3.4, 9.7, 2]}
func snap(f: String) -> void:
	main.hud.visible = false; await frames(4); await RenderingServer.frame_post_draw; var i := get_viewport().get_texture().get_image(); var wide := roundi(i.get_height() * (16.0 / 9.0 if f.contains("scene") else 9.0 / 7.0)); i = i.get_region(Rect2i((i.get_width() - wide) / 2, 0, wide, i.get_height())); i.resize(1600 if f.contains("scene") else 1080, 900 if f.contains("scene") else 840, Image.INTERPOLATE_LANCZOS); i.save_jpg(f.replace(".png", ".jpg"), 0.93); last = i; print("saved ", f.get_file())
