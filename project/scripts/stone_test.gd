class_name StoneTest
extends RocksTest
## Checks and pictures for the new rocks and logs (stone_model.gd).
##   -- --stones                  all checks. --only=build, look, drive or editor for one part, --these=name,name for some designs, --with=k10 for one truck
##   -- --stonepics=FOLDER        one picture of each (needs a window), --these=name,name for some, scene_garden and scene_pile for the two scenes

func _all() -> Array: return StoneModel.rocks().map(func(s): return s.id) + StoneModel.data().logs.map(func(s): return s.id)
func these() -> Array: var a: String = bot.arg("these"); return _all() if a == "" else Array(a.split(","))
func run() -> void:
	StoneModel.data()
	if bot.arg("stonepics") != "": await photos(bot.arg("stonepics")); return
	await wait(5); begin(); var only: String = bot.arg("only")
	if only in ["", "build"]: builds()
	if only in ["", "look"]: await looks()
	if only in ["", "drive"]: await drives()
	if only in ["", "editor"]: await editor()
	print("RESULT stones ", "all good" if fails == 0 else "%d FAILED" % fails); get_tree().quit()
## One design standing on the floor at its usual size.
func stand(id: String, at := Vector3.ZERO, yaw := 0.0, times := 1.0) -> StaticBody3D:
	var kind := "log" if StoneModel.is_log(id) else "rock"; var b := o._solid_body(kind, Vector3(0, SKY, 0) + at); b.rotation.y = yaw; var i := MeshInstance3D.new(); b.add_child(i); var far := 3.0
	if kind == "log":
		var s: Dictionary = StoneModel._logs[id]; var made := LogModel.build({"look": id, "radius": s.r * times, "length": s.l * times}); i.mesh = made.mesh; i.material_override = LogModel.mat(id); b.position.y += s.r * times * (0.86 if id != "split_half" else 0.55); far = s.l
		for p in made.pieces: var c := CollisionShape3D.new(); c.shape = RockModel._solid(p); b.add_child(c)
	else:
		var s: Dictionary = StoneModel.rocks().filter(func(x): return x.id == id)[0]; i.mesh = s.mesh; i.material_override = StoneModel.mat(s.look); i.scale = Vector3.ONE * s.size * times; far = s.size + 3.0
		for p in s.solids: var c := CollisionShape3D.new(); c.shape = p; c.scale = i.scale; b.add_child(c)
	o.add_child(b); o.mark(b.position, far); return b
func builds() -> void:
	ok("25 rocks and 10 logs", StoneModel.rocks().size() == 25 and StoneModel.data().logs.size() == 10); var names := {}; for id in _all(): names[id] = true
	ok("every one has its own name, and none is an old one", names.size() == 35 and RockModel.all().all(func(s): return not names.has(s.id)) and o.types.looks.keys().all(func(k): return not names.has(k)))
	ok("none is switched on yet, and the old shapes keep their numbers", StoneModel.on("rocks").is_empty() and StoneModel.on("logs").is_empty() and MapPacks.shapes().size() == 11 and RockModel.shape(4).id == "block_a" and RockModel.shape(11).id == StoneModel.rocks()[0].id)
	var bad := []; var most := 0
	for id in _all():
		var b := stand(id); var m: Mesh = b.get_child(0).mesh; var n: int = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3; most = maxi(most, n)
		if n < 60 or n > 470 or b.get_child_count() < 2 or not m.get_aabb().is_finite(): bad.append("%s %d" % [id, n])
		b.free()
	ok("every one builds, with 60 to 470 triangles", bad.is_empty(), "most %d %s" % [most, bad])
## Lines from all sides: is it solid where it is drawn, and nowhere else?
func looks() -> void:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for id in these():
		var b := stand(id); await wait(2); var i: MeshInstance3D = b.get_child(0); var t := i.mesh.generate_triangle_mesh(); var inv := i.global_transform.affine_inverse(); var r := RandomNumberGenerator.new(); r.seed = 5; var n := 0; var off := 0; var worst := 0.0; var box := i.global_transform * i.mesh.get_aabb(); var sum := 0.0
		for k in 1500:
			var d := Vector3(r.randf_range(-1, 1), r.randf_range(-1.4, 0.15), r.randf_range(-1, 1)).normalized(); var p := box.position + box.size * Vector3(r.randf(), r.randf(), r.randf()); p.y = maxf(p.y, SKY + 0.05); var from := p - d * 6.0
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 12.0, 1)); var s := t.intersect_ray(inv * from, (inv.basis * d).normalized()); var a: float = (h.position - from).length() if h and h.position.y > SKY + 0.02 else INF; var e: float = (i.global_transform * (s.position as Vector3) - from).length() if not s.is_empty() else INF
			if e != INF and (from + d * e).y < SKY + 0.02: e = INF
			if a == INF and e == INF: continue
			n += 1; var gap := absf(a - e) if a != INF and e != INF else 9.0
			if gap < 9.0: sum += gap; worst = maxf(worst, gap)
			if gap > 0.05: off += 1
		ok("%s is solid where you see it" % id, n > 300 and off < n * 0.06, "%d lines, %.1f%% off by more than 5 cm, usual %.1f mm" % [n, 100.0 * off / n, 1000.0 * sum / n]); b.queue_free()
## All of them switched on: the map editor puts them down, they are solid there, and a pack with them can be read. Switched off again, it cannot.
func editor() -> void:
	StoneModel.use(StoneModel.rocks().map(func(s): return s.id), StoneModel.data().logs.map(func(s): return s.id)); var me := MapEditTest.new(); me.main = main; me.bot = bot; me.set_physics_process(false); add_child(me); await me.edit(MapPacks.fresh("Stones")); var E: MapEditor = me.ed; var names := MapPacks.shapes().keys()
	ok("switched on, the editor lists 11 old and 25 new rocks", names.size() == 36 and names[4] == "block_a"); var i := 0; var at := {}; var spot := Vector3(60, 0, 40)
	for q in 40:
		var p := Vector3(60 + (q % 8) * 26, 0, 40 + (q / 8) * 26)
		if main.world.water_depth(me.ground(p.x, p.z)) == 0.0 and main.world.normal(p.x, p.z).y > 0.985 and main.world.mud.thick(p.x, p.z) == 0.0: spot = p; break
	for id in _all():
		var p: Vector3 = me.ground(spot.x - 18 + (i % 7) * 6.0, spot.z - 14 + (i / 7) * 7.0); i += 1; var o_: Dictionary; E.opt.wild = 0
		if StoneModel.is_log(id): var s: Dictionary = StoneModel._logs[id]; E.tool = "log"; E.opt.fixed = true; E.opt.look = id; E.opt.thick = s.r; E.opt.length = s.l + 1.0; o_ = E.make(p)
		else: E.tool = "rock"; E.opt.shape = id; E.opt.size = StoneModel.rocks().filter(func(s): return s.id == id)[0].size; E.opt.tall = 1.0; o_ = E.make(p)
		var k: int = E.number(); E.change("put down %s" % id, {k: o_}); at[id] = k
	await wait(20); var bad := []
	for id in at:
		var m: float = me.mismatch(at[id])
		if is_nan(m) or m > 0.06: bad.append("%s %.3f" % [id, m])
	ok("the editor puts down all 35, and they are solid where you see them", at.size() == 35 and E.layer.things.size() == 35 and bad.is_empty(), "%s" % [bad]); var fine := 0; var no := 0; var all: Array = E.layer.things.values().duplicate(true)
	for x in all: var r := MapPacks.Check.new(); if not r.thing(x).is_empty() and r.wrong == "": fine += 1
	E.layer.finish(); E.change("take all away", at.values().reduce(func(d, k): d[k] = null; return d, {})); await wait(3); StoneModel.use([], [])
	for x in all: var r := MapPacks.Check.new(); r.thing(x); no += int(r.wrong != "")
	ok("a pack with them can be read when they are on, and not when they are off", fine == 35 and no == 35, "%d and %d" % [fine, no])
## Can a truck get over it in the middle, with one side, or round it? And when it stops on it, does it come off again backwards?
func drives() -> void:
	for id in (Truck.TRUCKS if bot.arg("with") == "" else {bot.arg("with"): 1}):
		for up in [{}, BUILT]:
			use(id, up); var ways := {}
			for d in these():
				var said := []; var good := 0; var held := 0; var hurt := 0.0; var log_ := StoneModel.is_log(d); var w := 2.2 if log_ else StoneModel.rocks().filter(func(x): return x.id == d)[0].size as float; var pop := 0.0
				for q in [["over", 0.0], ["one side", 0.78], ["round", w + 1.45]]:
					if q[0] == "round" and good > 0: continue      # it is needed only when nothing else works
					var b := stand(d, Vector3(q[1], 0, 0), PI * 0.5 if log_ else 0.0); var r: Array = await climb(1.7, 11.0, 5.2); hurt = maxf(hurt, r[4]); pop = maxf(pop, r[2])
					if r[0]: good += 1; said.append(q[0])
					else:
						var ok_ := await back(); if not ok_: held += 1
						said.append("%s: %s" % [q[0], "stops, backs off" if ok_ else "HELD"])
					b.queue_free(); await wait(2)
				ways[d] = said; ok("%s %s: %s" % [id, "built" if up.size() else "stock", d], good > 0 and held == 0 and hurt < 0.05 and pop < 3.4, "%s%s" % [", ".join(PackedStringArray(said)), "  damage %.2f, up %.1f m/s" % [hurt, pop] if hurt > 0.0 or pop > 2.6 else ""])
## Reverse, a little to each side if need be. True when it got away from the thing.
func back() -> bool:
	var t: Truck = main.truck; var n := 0
	while n < 2400 and t.global_position.z < 4.6: t.throttle = 0.0; _reverse(t, n); await get_tree().physics_frame; n += 1
	idle(); return t.global_position.z >= 4.6
func _reverse(t: Truck, n: int) -> void: t.brake = 0.75 if t.speed() > -1.8 else 0.0; t.steer_in = [0.0, 0.0, 0.7, -0.7][n / 300 % 4]

# ---------- pictures
func ground_() -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(300, 2, 300); c.shape = s; c.position.y = SKY - 1.0; b.add_child(c); add_child(b); var i := MeshInstance3D.new(); var m := PlaneMesh.new(); m.size = Vector2(900, 900); var k := StandardMaterial3D.new(); k.albedo_texture = load("res://tex/dirt.png"); k.uv1_scale = Vector3.ONE * 330.0; k.albedo_color = Color(0.66, 0.66, 0.6); k.roughness = 1.0; k.metallic_specular = 0.1; k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; m.material = k; i.mesh = m; i.position.y = SKY; b.add_child(i)
func snap(dir: String, nm: String, from: Vector3, at: Vector3, fov: float) -> void:
	var c: Camera3D = main.cam; main.set_process(false); c.fov = fov; c.global_position = from + Vector3.UP * SKY; c.look_at(at + Vector3.UP * SKY); for k in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw; var p := get_viewport().get_texture().get_image(); var h := p.get_height(); var w := h * 9 / 7; p = p.get_region(Rect2i((p.get_width() - w) / 2, 0, w, h)); p.resize(1080, 840, Image.INTERPOLATE_LANCZOS); p.save_png(dir + "/" + nm + ".png"); print("shot ", nm)
func photos(dir: String) -> void:
	await wait(5); o = main.obstacles; main.menu._go(); main.hud.modulate.a = 0.0; main.hud._left = 0.0; main.hour = 10.0; bot.active = true; main.settings.fuel = false; ground_(); main.world.visible = false; main.jobs.quiet = true
	use("ridgeback", {"tires": 1}); var t: Truck = main.truck; t.place(Vector3(-2.65, SKY + 1.0, -2.2), deg_to_rad(202.0)); await wait(200); t.freeze = true; main._daylight(); var close := bot.arg("close") != ""
	for id in these():
		if id.begins_with("scene_"): continue
		var log_ := StoneModel.is_log(id); var b := stand(id, Vector3(0.35, 0, 0.9) if log_ else Vector3(0.3, 0, 0.4), deg_to_rad((250.0 if id == "root_ball" else 68.0) if log_ else 62.0 if id == "whaleback" else 18.0))
		if close: await snap(dir, id, Vector3(1.7, 1.25, 3.4) if not log_ else Vector3(3.1, 1.2, 3.4), Vector3(0.3, 0.35, 0.3), 42.0)
		elif log_: await snap(dir, id, Vector3(2.9, 2.0, 6.2), Vector3(-0.2, 0.36, 0.0), 42.0)
		else: await snap(dir, id, Vector3(2.3, 1.85, 5.5), Vector3(-0.35, 0.47, 0.0), 41.0)
		b.queue_free(); await wait(2)
	var want: String = bot.arg("these")
	if want == "" or "scene_garden" in want:      # a rock garden in granite country: [name, x, z, turned, size]
		var all := []
		for q in [["split_boulder", 2.75, -1.9, 40, 1.15], ["flat_slab", -0.2, -0.2, 95, 1.0], ["pyramid", -2.7, 0.9, 10, 0.9], ["buried_egg", 1.1, 2.6, 30, 0.75], ["whaleback", -3.3, -4.2, 20, 1.0], ["jagged_granite", 3.2, 1.6, 70, 1.1], ["flat_slab", 0.7, -3.9, 200, 0.95], ["talus_block", -2.6, 3.0, 120, 0.8], ["buried_egg", -0.9, -6.2, 90, 0.8], ["split_boulder", 3.4, -6.6, 130, 1.3], ["river_boulder", -1.0, 1.7, 60, 0.4], ["pyramid", -0.5, 3.7, 200, 0.5], ["jagged_granite", -4.6, -1.2, 150, 1.2]]: all.append(stand(q[0], Vector3(q[1], 0, q[2]), deg_to_rad(q[3]), q[4]))
		t.freeze = false; t.place(Vector3(0.1, SKY + 1.5, -0.6), PI + 0.12); await wait(240); t.freeze = true; await snap(dir, "scene_garden", Vector3(3.9, 3.5, 7.6), Vector3(0.0, 0.25, -0.6), 47.0)
		for b in all: b.queue_free()
	if want == "" or "scene_pile" in want:      # [name, x, y, z, turned, tipped]
		var all := []
		for q in [["old_giant", 0.0, 0.0, -1.6, 88, 0], ["fresh_cut", 0.1, 0.0, -0.45, 84, 0], ["branch_stubs", -0.3, 0.0, 0.35, 95, 0], ["mossy_rotten", 0.5, 0.52, -0.05, 91, 2], ["burnt", 0.9, 0.0, 1.25, 72, 0], ["silver_birch", -0.2, 0.0, 2.1, 104, 0], ["driftwood", 1.6, 0.62, -0.7, 60, -7], ["root_ball", -3.6, 0.0, 1.1, 24, 0], ["hollow", 3.7, 0.0, -0.6, 20, 0], ["split_half", 1.6, 0.0, 3.0, 78, 0]]: var b := stand(q[0], Vector3(q[1], q[2], q[3]), deg_to_rad(q[4])); b.rotate_object_local(Vector3.RIGHT, deg_to_rad(q[5])); all.append(b)
		t.freeze = false; t.place(Vector3(-3.4, SKY + 1.0, -4.3), deg_to_rad(205.0)); await wait(200); t.freeze = true; await snap(dir, "scene_pile", Vector3(4.2, 3.9, 7.8), Vector3(0.0, 0.2, 0.0), 47.0)
		for b in all: b.queue_free()
	get_tree().quit()
