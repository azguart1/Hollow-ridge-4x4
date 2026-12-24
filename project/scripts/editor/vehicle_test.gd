class_name VehicleTest
extends Node
## Checks for the vehicle editor: -- --vehedit   pictures: -- --vehpics=FOLDER [--only=list,shape,...] (needs a window). test_driver.gd starts these.
var main
var bot: TestDriver
var fails := 0
var ed: VehicleEditor
func ok(nm: String, good: bool, note := "") -> void: fails += int(not good); print("CHECK ", "ok   " if good else "FAIL ", nm, "  ", note)
func frames(n: int) -> void:
	for k in n: await get_tree().process_frame
func steps(n: int) -> void:
	for k in n: await get_tree().physics_frame

# ---------- the checks
func run() -> void:
	await frames(3); ed = main.vehedit; main.settings.fuel = false; main.jobs.quiet = true; var only := bot.arg("only"); clean()
	for nm in ["kit", "every", "mixes", "same", "tilt", "glb", "hostile", "fuzz", "zip", "gone", "share", "pad", "warm", "tow"]:
		if only == "" or nm in only.split(","): var t := Time.get_ticks_msec(); await call(nm); print("  (%s took %.1f s)" % [nm, (Time.get_ticks_msec() - t) / 1000.0])
	if only == "late": await late()
	if ed.mode == "test": ed.end_test()
	ed.leave(); clean(); print("VEHEDIT DONE ", fails, " failed"); get_tree().quit(int(fails > 0))
func clean() -> void:
	for f in VehicleFiles.folders(): VehicleFiles.remove(f)
	for d in [VehicleFiles.OUT, VehicleFiles.IN]: if DirAccess.dir_exists_absolute(d): for f in DirAccess.get_files_at(d): DirAccess.remove_absolute(d + "/" + f)
func lead(i := 0) -> void: ed.enter(); ed.is_new = true; ed.begin(VehiclePresets.make(i))
## Is what stands on the table a whole truck?
func sound_body() -> String:
	var t := ed.truck; if t.wheels.size() != 4: return "wheels %d" % t.wheels.size()
	var b := AABB(); var n := 0
	for m in t.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		var q: AABB = m.mesh.get_aabb(); if not q.is_finite(): return "a shape without an end"
		b = b.merge(q); n += 1
	return "" if n > 4 and b.size.length() < 14.0 and b.size.length() > 2.0 else "%d shapes, %s" % [n, b.size]
func kit() -> void:
	lead(); await frames(5); ok("a kit truck stands on the table", ed.mode == "edit" and sound_body() == "" and ed.spec.kind == "kit", sound_body()); var before := VehicleFiles.neat(ed.d)
	ed.put("kit/width", 2.0); await frames(2); ok("a slider changes it", absf(ed.spec.kit.width - 2.0) < 0.001 and ed.nums.wide > 1.9); ok("Undo and Redo light up", not ed._undo_btn.disabled and ed._redo_btn.disabled)
	ed.undo(); ok("undo puts it back", VehicleFiles.neat(ed.d) == before); ed.redo(); ok("redo does it again", ed.d.kit.width == 2.0 and absf(ed.spec.kit.width - 2.0) < 0.001)
	for i in 9: ed.put("mass", 1500.0 + i * 50)
	ed.undo(); ok("one long drag is one step", ed.d.mass == 1950, str(ed.d.mass)); ed.put("kit/trim", 8.0); ok("a color is kept as numbers", ed.d.kit.trim is Array and ed.is_changed("kit/trim")); ed.reset("kit/trim"); ok("reset puts one value back", not ed.is_changed("kit/trim") and ed.d.kit.width == 2.0)
	var was: float = ed.value("eye/1"); ed.put("eye/1", was + 0.2); ed.apply(); ok("a place can be moved", absf(ed.spec.eye.y - was - 0.2) < 0.01 and ed.is_changed("eye/1")); ed.reset("eye/1"); ed.apply(); ok("and goes back to working itself out", not ed.d.has("eye") and absf(ed.spec.eye.y - was) < 0.01)
	ed.put("comes_with/winch", 1.0); ed.put("comes_with/lockers", 1.0); ed.apply(); ok("it can come with upgrades", ed.truck.level("winch") == 1 and ed.truck.level("lockers") == 1 and ed.truck.level("snorkel") == 0)
	ed.d.name = "Test Badger"; ok("it saves", ed.save() and not ed.dirty()); var id: String = ed.d.id; var s: Dictionary = Truck.TRUCKS[id]; ok("and is in the list of trucks", s.name == "Test Badger" and s.has("own") and s.mass == 1950.0)
	var text := FileAccess.get_file_as_string("user://trucks/%s/truck.json" % id); VehicleFiles.refresh(); var a := Truck.TRUCKS[id].duplicate(true) as Dictionary; ok("reading it again gives the same truck", str(a) == str(s) and JSON.parse_string(text) == JSON.parse_string(VehicleFiles.neat(ed.d)))
	# driving it, with everything as it was afterwards
	var mine: Truck = main.truck; var at := mine.global_transform; var m0: int = main.save.money; var st: String = main.state; ed.test(); var t: Truck = main.truck; await steps(120); ok("the test drive starts on the field", main.state == "test" and t != mine and t.global_basis.y.y > 0.97 and t.linear_velocity.length() < 0.3 and not get_tree().paused, "up %.2f, speed %.2f" % [t.global_basis.y.y, t.linear_velocity.length()])
	bot.active = true; ed.go_to(1); await steps(100); t.mode = 2; var y0 := t.global_position.y; var top := y0; for k in 900: t.throttle = clampf((3.0 - t.speed()) * 0.8 + 0.25, 0.0, 1.0); await get_tree().physics_frame; top = maxf(top, t.global_position.y)
	ok("it drives up the hill", top - y0 > 2.6, "%.1f m up" % (top - y0)); ed.go_to(3); await steps(100); t.mode = 1; var lean := 0.0
	for k in 700: t.throttle = clampf((2.5 - t.speed()) * 0.8 + 0.2, 0.0, 1.0); t.steer_in = clampf(t.global_basis.z.signed_angle_to(Vector3(0, 0, 1), Vector3.UP) * 2.0 + (t.global_position.x - VehicleYard.MID.x - 0.8) * 0.3, -1, 1); await get_tree().physics_frame; lean = maxf(lean, rad_to_deg(t.global_basis.y.angle_to(Vector3.UP)))
	ok("it leans on the side slope and stays on its wheels", lean > 18.0 and lean < 40.0, "%d°" % lean)
	for i in [4, 5]:
		ed.go_to(i); await steps(90); t.mode = 2
		for k in 1300: t.throttle = clampf((1.6 - t.speed()) * 0.9 + 0.25, 0.0, 1.0); t.steer_in = clampf(t.global_basis.z.signed_angle_to(Vector3(0, 0, 1), Vector3.UP) * 1.5, -1, 1); await get_tree().physics_frame
	ok("it gets over the logs", z0_of(5) - t.global_position.z > 9.0, "%.1f m" % (z0_of(5) - t.global_position.z)); main.hud.queue_redraw(); await frames(2); main.store(); bot.active = false
	ed.end_test(); await frames(3); ok("after it everything is as it was", main.truck == mine and mine.global_transform.is_equal_approx(at) and main.save.money == m0 and main.state == st and ed.mode == "edit" and ed.d.id == id and not FileAccess.file_exists(main.path(0)))
	ed.leave(); ok("closing goes back to Tools on the title screen", main.menu.page == "tools" and main.state == "title" and main.cam.current and not Truck.TRUCKS.has(VehicleFiles.DRAFT) and mine.process_mode == Node.PROCESS_MODE_PAUSABLE)
func z0_of(i: int) -> float: return ed.yard.start(i)[0].z if ed.yard else 0.0
## Each line of each page, at both ends and in the middle.
func every() -> void:
	lead(); var tried := 0; var bad := []; var first := VehicleFiles.neat(ed.d)
	for page in ed.pages.names():
		for l in ed.pages.lines(page):
			if not l.has("path") or l.t == "text": continue
			var ends := [l.lo, l.hi] if l.t == "num" else range(l.names.size()) if l.t == "choice" else [0, ed.pages.palette_of(l.path).size() - 1]; var was: float = ed.value(l.path)
			for v in ends:
				ed._last = ""; ed.put(l.path, float(v)); ed.apply(); tried += 1; var why := ed.note if ed.note.begins_with("Not possible") else sound_body()
				if absf(ed.value(l.path) - float(v)) > 0.006 * maxf(1.0, absf(v)): why = "it became %s" % ed.value(l.path)
				if why != "": bad.append([l.path, v, why]); ed.note = ""
			ed._last = ""; ed.reset(l.path)
			if absf(ed.value(l.path) - was) > 0.006 * maxf(1.0, absf(was)): bad.append([l.path, "reset", was, ed.value(l.path)])
			ed.undo_ = ed.undo_.slice(-12)
	ok("every value can be set to both ends", bad.is_empty() and tried > 150, "%d tried  %s" % [tried, str(bad.slice(0, 6))]); ed.apply(); var r := TruckLibrary.Reader.new(); var s := r.take(JSON.parse_string(first), "user://x"); ok("and all resets together give the first truck", str(s.kit) == str(ed.spec.kit) and str(VehicleNumbers.of(s)) == str(ed.nums), "%s" % [ed.nums])
	ed.leave()
## Any mix of sliders must give a truck, never a mess.
func mixes() -> void:
	lead(); var rng := RandomNumberGenerator.new(); rng.seed = 5; var bad := []; var start := ed.d.duplicate(true)
	for i in 70:
		ed.d = start.duplicate(true)
		for n in VehicleKit.NUMBERS: var a: Array = VehicleKit.NUMBERS[n]; ed.d.kit[n] = [a[0], a[1], rng.randf_range(a[0], a[1])][rng.randi() % 3]
		for n in VehicleKit.CHOICES: ed.d.kit[n] = rng.randi() % VehicleKit.CHOICES[n][1].size()
		ed.d.base = rng.randf_range(1.8, 5.2); ed.d.radius = rng.randf_range(0.32, 0.8); ed.d.comes_with = {"winch": 1, "snorkel": 1, "lights": 1, "armor": 2}; ed.note = ""; ed.apply()
		if ed.note.begins_with("Not") or sound_body() != "": bad.append([i, ed.note, sound_body(), ed.d.kit.body])
	ok("70 wild mixes all give a truck", bad.is_empty(), str(bad.slice(0, 4))); ed.d = start; ed.leave()
## A flat floor high above the map, tilted if asked.
func floor_(roll := 0.0, pitch := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(60, 2, 200); c.shape = s; c.position.y = -1.0; b.add_child(c); b.position.y = 400.0; b.rotation = Vector3(pitch, 0, roll); add_child(b); return b
func course(id: String, up := {}) -> Array:
	var t: Truck = main.truck; main.save.truck = id; main.save.up[id] = up; t.setup(main, id, up, Color.RED, 0.0); t.mode = 1; t.locked = false; t.place(Vector3(0, 401.1, 60), 0.0); await steps(150); var out := []
	for k in 700: t.throttle = 0.8 if k < 400 else 0.0; t.brake = 1.0 if k > 560 else 0.0; t.steer_in = 0.35 if k > 150 and k < 300 else -0.35 if k >= 300 and k < 420 else 0.0; await get_tree().physics_frame; if k % 100 == 99: out.append(t.global_position)
	t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; return out
func same() -> void:
	main.menu._go(); bot.active = true; var f := floor_()
	for id in VehicleFiles.game.keys():
		var d := VehicleFiles.copy_of(id); var w := VehicleFiles.save(d); if w != "": ok("a copy of %s can be saved" % id, false, w); continue
		var a := await course(id); var b := await course(d.id); var far := 0.0; for i in a.size(): far = maxf(far, a[i].distance_to(b[i]))
		ok("a copy of the %s drives the same" % VehicleFiles.game[id].name, far < 0.02 and a[-1].distance_to(a[0]) > 10.0, "%.4f m apart after %.0f m" % [far, a[-1].distance_to(a[0])])
	f.free(); main.save.truck = "ridgeback"; main.respawn_truck(true); clean(); back_to_title()
func back_to_title() -> void: bot.active = false; main.menu.show_title()
## Do the numbers on the right side of the editor tell the truth? Tips a floor until the truck falls.
func tilt() -> void:
	main.menu._go(); bot.active = true; var off := []; var t: Truck = main.truck
	for q in [["yj", {}], ["oldmule", {}], ["high", {"weight_height": 0.7}], ["narrow", {"track": 1.3, "weight_height": 0.35}], ["steep", {}]]:
		var id: String = q[0]
		if not Truck.TRUCKS.has(id): var d := VehiclePresets.make(3 if id == "steep" else 0); d.merge(q[1], true); VehicleFiles.save(d); id = d.id
		var s: Dictionary = Truck.TRUCKS[id]; var n := VehicleNumbers.of(s); var f := floor_(); t.setup(main, id, {}, Color.RED, 0.0); t.place(Vector3(0, 401.2, 0), 0.0); await steps(150); var fell := 0.0; var deg := 0.0
		if q[0] == "steep": f.free(); continue
		while fell == 0.0 and deg < 66.0:      # sticky floor: we want to know when it tips, not when it slides
			deg += 0.05 if deg < n.tip - 14.0 else 0.008; f.rotation.z = deg_to_rad(deg); t.handbrake = true; for w in t.wheels: w.mu = 3.0
			await get_tree().physics_frame
			if t.global_basis.y.angle_to(f.global_basis.y) > deg_to_rad(22.0): fell = deg
			if Vector2(t.global_position.x, t.global_position.y - 400.0).length() > 15.0: break
		off.append("%s said %.0f, fell %s" % [q[0], n.tip, "%.0f" % fell if fell > 0.0 else "never, slid at %.0f" % deg])
		if fell > 0.0: ok("%s falls over about where the editor says" % q[0], absf(fell - n.tip) < 7.0, off[-1])
		else: ok("%s slides before it falls over" % q[0], n.tip > 40.0, off[-1])
		f.free()
	# and how steep a hill
	for q in [[1.0, {}], [0.35, {"torque": 150, "mass": 2600}]]:
		var d := VehiclePresets.make(0); d.merge(q[1], true); VehicleFiles.save(d); var n := VehicleNumbers.of(Truck.TRUCKS[d.id]); var best := 0; t.handbrake = false
		for deg in [10, 15, 20, 25, 30, 35, 40]:
			var f := floor_(0.0, deg_to_rad(deg)); t.setup(main, d.id, {}, Color.RED, 0.0); t.mode = 2; var up := f.global_basis.y; t.place(Vector3(0, 400, 0) + up * 1.0, 0.0, up); await steps(120); var y := t.global_position.y
			for k in 480: t.throttle = 1.0; await get_tree().physics_frame
			t.throttle = 0.0; var good := t.global_position.y - y > 2.0; f.free()
			if good: best = deg
			else: break
		ok("it climbs about as steep as the editor says", absf(best - n.climb) <= 7.0, "said %d (%s), climbed %d" % [n.climb, n.climb_why, best])
	main.save.truck = "ridgeback"; main.respawn_truck(true); clean(); back_to_title()
## A little truck model as a .glb file, made here: boxes and round wheels, named and sized like somebody else would.
static func model(file: String, names := true, scale_ := 1.0, turn := 0.0, wheels := true, picture := true) -> void:
	var root := Node3D.new(); root.name = "Scene"; var car := Node3D.new(); car.name = "Car"; car.scale = Vector3.ONE * scale_; car.rotation.y = turn; root.add_child(car); car.owner = root
	var add := func(nm: String, mesh: Mesh, at: Vector3, m: Material, rot := Vector3.ZERO) -> void: var i := MeshInstance3D.new(); i.name = nm; mesh.surface_set_material(0, m); i.mesh = mesh; i.position = at; i.rotation = rot; car.add_child(i); i.owner = root
	var b := func(s: Vector3) -> Mesh: var q := BoxMesh.new(); q.size = s; var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays()); return a
	var paint := TruckModel.mat(Color(0.2, 0.6, 0.9)); paint.resource_name = "CarPaint"; var glass := TruckModel.mat(Color(0.1, 0.1, 0.1)); glass.resource_name = "Window"; var skin := TruckModel.mat(Color.WHITE); skin.resource_name = "Wood panel"
	if picture: var im := Image.create(64, 64, false, Image.FORMAT_RGB8); im.fill(Color(0.6, 0.4, 0.2)); im.fill_rect(Rect2i(0, 0, 64, 20), Color(0.4, 0.25, 0.1)); skin.albedo_texture = ImageTexture.create_from_image(im)
	add.call("Body" if names else "Cube", b.call(Vector3(1.8, 0.6, 4.2)), Vector3(0, 0.95, 0), paint); add.call("Cab" if names else "Cube_001", b.call(Vector3(1.6, 0.6, 1.6)), Vector3(0, 1.55, 0.1), glass); add.call("Bed" if names else "Cube_002", b.call(Vector3(1.7, 0.12, 1.4)), Vector3(0, 1.3, -1.35), skin); add.call("Headlights" if names else "Cube_003", b.call(Vector3(1.5, 0.15, 0.1)), Vector3(0, 1.0, 2.12), skin)
	if wheels:
		for q in [["Wheel_FL", 0.8, 1.35], ["Wheel_FR", -0.8, 1.35], ["Wheel_RL", 0.8, -1.35], ["Wheel_RR", -0.8, -1.35]]:      # this one looks along +z, as most models do
			var c := CylinderMesh.new(); c.top_radius = 0.42; c.bottom_radius = 0.42; c.height = 0.28; var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.get_mesh_arrays()); var r := TruckModel.mat(Color(0.05, 0.05, 0.05)); r.resource_name = "Tyre"; add.call(q[0] if names else "Cylinder_%d" % hash(q[0]), a, Vector3(q[1], 0.42, q[2]), r, Vector3(0, 0, PI * 0.5))
	var st := GLTFState.new(); var doc := GLTFDocument.new(); doc.append_from_scene(root, st); var f := FileAccess.open(file, FileAccess.WRITE); f.store_buffer(doc.generate_buffer(st)); f.close(); root.free()
func glb() -> void:
	var tmp := "user://test_models"; DirAccess.make_dir_recursive_absolute(tmp); ed.enter()
	for q in [["named", true, 1.0, 0.0, true], ["nameless", false, 1.0, 0.0, true], ["centimeters", true, 100.0, 0.0, true], ["sideways", false, 1.0, PI * 0.5, true]]:
		var f: String = tmp + "/" + q[0] + ".glb"; model(f, q[1], q[2], q[3], q[4]); ed.new_from_model(f); var P: Dictionary = ed.d.get("parts", {}); var right := ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"].all(func(r): return P.get(r, []).size() == 1)
		ok("a %s model is understood" % q[0], ed.mode == "edit" and right and absf(ed.d.base - 2.7) < 0.03 and absf(ed.d.track - 1.6) < 0.03 and absf(ed.d.radius - 0.42) < 0.02 and sound_body() == "", "%s base %.2f track %.2f tire %.2f long %.2f. %s" % [ed.mode, ed.d.get("base", 0), ed.d.get("track", 0), ed.d.get("radius", 0), ed.nums.get("long", 0), ed.note])
		if q[1]: var ps := VehicleGlb.pieces(ed.pages.file()); var z: float = (VehicleGlb._fix(ed.d) * ps.pieces.Headlights.box).get_center().z; ok("  its front looks forward", z < -1.5, "%.2f" % z)
	ed.page = "Model"; ed.show_edit(); await frames(4); var b0: float = ed.d.base; ed.put("fix/scale", ed.d.fix.scale * 1.2); ed.apply(); ok("bigger means a longer wheelbase and bigger tires", absf(ed.d.base - b0 * 1.2) < 0.03 and absf(ed.d.radius - 0.504) < 0.02, "%.2f %.2f" % [ed.d.base, ed.d.radius]); ed.undo(); ok("undo", absf(ed.d.base - b0) < 0.001)
	ed.pages.turn(1, 180.0); ok("turned around, the wheels keep their right places", ed.spec.model != "" and TruckGlb._load(ed.spec.model).has("wheel_fl") and absf(ed.d.base - b0) < 0.03 and sound_body() == ""); ed.undo()
	var who: String = ed.d.parts.wheel_fl[0]; ed.put("piece/" + who, float(VehicleGlb.ROLES.find("none"))); ed.apply(); ok("without one wheel the others stand in for it", TruckGlb._load(ed.spec.model).has("wheel_fl")); ed.undo()
	ed.put("look/Wood panel", float(VehicleGlb.LOOKS.find("chrome"))); ed.apply(); ed.undo(); ed.d.name = "Glb Goat"; ok("it saves", ed.save()); var id: String = ed.d.id; ed.test(); bot.active = true; await steps(150); var t: Truck = main.truck; var p := t.global_position; ok("and stands on its wheels", t.global_basis.y.y > 0.98 and t.linear_velocity.length() < 0.2, "%.2f" % t.global_basis.y.y)
	for k in 480: t.throttle = 0.6; await get_tree().physics_frame
	ok("and drives", t.global_position.distance_to(p) > 5.0); bot.active = false; ed.end_test(); model(tmp + "/bare.glb", true, 1.0, 0.0, false); ed.new_from_model(tmp + "/bare.glb"); ok("a model without wheels gets ours, and the editor says so", ed.truck.wheels[0].node != null and VehicleNumbers.check(ed.spec).any(func(c): return "No wheels" in c[1]) and sound_body() == "", str(VehicleNumbers.check(ed.spec)))
	DirAccess.make_dir_recursive_absolute(VehicleFiles.IN); model(VehicleFiles.IN + "/found.glb"); ed.show_new(); var b := main.menu._buttons().filter(func(q): return q.text.begins_with("found.glb")) as Array; ok("a model in the import folder is offered", b.size() == 1); b[0].pressed.emit(); ok("and opens", ed.mode == "edit" and ed.d.name == "found", str(ed.d.get("name")))
	var out := VehicleFiles.export_zip(id); ok("it packs with its model", out[1] == "" and VehicleFiles.zip_list(out[0]).size() == 2, str(out)); VehicleFiles.remove(id); var w := VehicleFiles.import_zip(out[0]); ok("and comes back the same", w == "" and Truck.TRUCKS.has(id) and Truck.TRUCKS[id].got and Truck.TRUCKS[id].base == ed_base(b0), w)
	ed.leave(); clean(); for f in DirAccess.get_files_at(tmp): DirAccess.remove_absolute(tmp + "/" + f)
func ed_base(b: float) -> float: return snappedf(b, 0.001)
## Files made to break things.
func hostile() -> void:
	var tmp := "user://test_models"; DirAccess.make_dir_recursive_absolute(tmp); var f := tmp + "/good.glb"; model(f); var b := FileAccess.get_file_as_bytes(f); var n := b.decode_u32(12); var j: Dictionary = JSON.parse_string(b.slice(20, 20 + n).get_string_from_utf8()); var bin := b.slice(28 + n)
	ok("the good one is fine", VehicleGlb.check(f).wrong == "", str(VehicleGlb.check(f).wrong)); var bad := {}
	bad.empty = PackedByteArray(); bad.text = "hello, I am a truck".to_utf8_buffer(); bad.cut = b.slice(0, b.size() / 2); bad.head = b.slice(0, 24); var big := b.duplicate(); big.encode_u32(12, 0x7fffffff); bad.length = big; bad.script = "extends Node\nfunc _init(): OS.crash(\"x\")".to_utf8_buffer()
	var pack := func(nm: String, change: Callable) -> void: var x := j.duplicate(true); change.call(x); bad[nm] = VehicleGlb._pack(x, bin)
	pack.call("no_shapes", func(x): x.meshes = []); pack.call("other_file", func(x): x.buffers[0].uri = "../../save1.json"); pack.call("web", func(x): x.images[0] = {"uri": "http://example.com/a.png"}); pack.call("index", func(x): x.accessors[int(x.meshes[0].primitives[0].indices)].bufferView = 0; x.accessors[int(x.meshes[0].primitives[0].indices)].componentType = 5125); pack.call("count", func(x): x.accessors[int(x.meshes[0].primitives[0].attributes.POSITION)].count = 999999999)
	pack.call("offset", func(x): x.bufferViews[0].byteOffset = 1e12); pack.call("minus", func(x): x.bufferViews[0].byteLength = -5); pack.call("circle", func(x): x.nodes[0].children = [0]); pack.call("ring", func(x): x.nodes[1].children = [0]; x.nodes[0].children = [1]); pack.call("two_parents", func(x): x.nodes[1].children = [3]; x.nodes[2].children = [3]); pack.call("list", func(x): x.nodes = "all of them"); pack.call("draco", func(x): x.extensionsRequired = ["KHR_draco_mesh_compression"]); pack.call("node", func(x): x.nodes[2].mesh = 4000); pack.call("child", func(x): x.nodes[0].children = [77])
	pack.call("deep", func(x): for i in 300: x.nodes.append({"children": [x.nodes.size() + 1]} if i < 299 else {"name": "end"})); pack.call("many", func(x): for i in 3000: x.nodes.append({"mesh": 0})); pack.call("heavy", func(x): for i in 1400: x.nodes.append({"mesh": 4}) )
	var png := bin.duplicate(); var v: Dictionary = j.bufferViews[int(j.images[0].bufferView)]; var at := int(v.get("byteOffset", 0)); png[at + 16] = 0; png[at + 17] = 1; png[at + 18] = 0; bad.picture = VehicleGlb._pack(j, png); var nan := bin.duplicate(); var pa: Dictionary = j.accessors[int(j.meshes[0].primitives[0].attributes.POSITION)]; nan.encode_float(int(j.bufferViews[int(pa.bufferView)].get("byteOffset", 0)) + int(pa.get("byteOffset", 0)), NAN); bad.nan = VehicleGlb._pack(j, nan)
	var through := []
	for k in bad: FileAccess.open(tmp + "/bad.glb", FileAccess.WRITE).store_buffer(bad[k]); var w: String = VehicleGlb._check(tmp + "/bad.glb").wrong; if w == "": through.append(k)
	ok("%d broken or nasty models are refused" % bad.size(), through.is_empty(), str(through)); ok("in words a person understands", "triangles" in VehicleGlb._many(300000) and "thousand" in VehicleGlb._many(300000))
	var x := j.duplicate(true); x.extras = {"script": "evil"}; x.nodes[0].extras = {"script": "res://x.gd"}; x.extensions = {"GODOT_physics": {}}; x.nodes[0].extensions = {"KHR_lights_punctual": {"light": 0}}; x.animations = [{"channels": 5}]; x.skins = "no"; FileAccess.open(tmp + "/extra.glb", FileAccess.WRITE).store_buffer(VehicleGlb._pack(x, bin)); var c := VehicleGlb._check(tmp + "/extra.glb"); var inner: String = (c.bytes as PackedByteArray).slice(20, 20 + (c.bytes as PackedByteArray).decode_u32(12)).get_string_from_utf8()
	ok("extras and extensions are thrown away, the shape stays", c.wrong == "" and not "extras" in inner and not "evil" in inner and not "extensions" in inner and VehicleGlb.pieces(tmp + "/extra.glb").size() > 0)
	# folders
	for q in [["a", {"id": "../../evil", "name": "x", "about": "y", "kit": {}}], ["b", {"id": "bee", "name": "x", "about": "y", "kit": {"width": 1e300}, "mass": 1500, "torque": 300, "base": 2.5, "track": 1.6, "radius": 0.45, "price": 1}], ["c", {"id": "cee", "model": "../save1.json"}], ["d", {"id": "dee", "name": "x", "about": "y", "model": "game:nothing", "price": 1}], ["e", {"id": "ridgeback", "name": "x", "about": "y", "kit": {}, "mass": 1500, "torque": 300, "base": 2.5, "track": 1.6, "radius": 0.45, "price": 1}]]: DirAccess.make_dir_recursive_absolute("user://trucks/" + q[0]); FileAccess.open("user://trucks/%s/truck.json" % q[0], FileAccess.WRITE).store_string(JSON.stringify(q[1]))
	DirAccess.make_dir_recursive_absolute("user://trucks/f"); FileAccess.open("user://trucks/f/truck.json", FileAccess.WRITE).store_string("[".repeat(60000)); var had := Truck.TRUCKS.size(); VehicleFiles.refresh(); ok("bad truck folders are skipped, each with a reason", Truck.TRUCKS.size() == had and VehicleFiles.trouble.size() == 6, str(VehicleFiles.trouble)); ed.enter(); ok("the list shows them", VehicleFiles.all().filter(func(t): return t.wrong != "").size() == 6 and ed.mode == "list"); ed.leave()
	for k in ["a", "b", "c", "d", "e", "f"]: VehicleFiles.remove(k)
	ok("and they can be deleted", VehicleFiles.folders().is_empty()); VehicleFiles.remove("../saves"); VehicleFiles.remove(".."); ok("deleting never leaves the folder", DirAccess.dir_exists_absolute("user://"))
	VehicleFiles.state().trying = "crashy_1"; VehicleFiles.keep(); VehicleFiles._state = {}; ok("a model that stopped the game is left off the next time", VehicleFiles.state().off.has("crashy_1") and VehicleFiles.state().trying == ""); VehicleFiles._state.off = []; VehicleFiles.keep()
	for q in DirAccess.get_files_at(tmp): DirAccess.remove_absolute(tmp + "/" + q)
## Random damage: whatever happens, the game must go on.
func fuzz() -> void:
	var tmp := "user://test_models"; DirAccess.make_dir_recursive_absolute(tmp); var f := tmp + "/f.glb"; model(f); var b := FileAccess.get_file_as_bytes(f); var n := b.decode_u32(12); var rng := RandomNumberGenerator.new(); rng.seed = 11; var passed := 0
	for i in 400:
		var x := b.duplicate()
		for k in rng.randi_range(1, 6): x[rng.randi_range(12, 20 + n) if i % 3 > 0 else rng.randi_range(0, x.size() - 1)] = [rng.randi() & 255, 48 + rng.randi() % 10][i % 2]
		FileAccess.open(f, FileAccess.WRITE).store_buffer(x); var c := VehicleGlb._check(f)
		if c.wrong == "": passed += 1; VehicleGlb._open.clear(); VehicleGlb.guess(f)
	ok("400 randomly damaged models do no harm", true, "%d were still readable" % passed); DirAccess.remove_absolute(f); VehicleGlb._open.clear()
func zip() -> void:
	var d := VehiclePresets.make(6); VehicleFiles.save(d); var r := VehicleFiles.export_zip(d.id); ok("a kit truck packs into one .zip", r[1] == "" and FileAccess.file_exists(r[0]) and VehicleFiles.zip_list(r[0]).keys() == ["truck.json"], str(r)); var a: Dictionary = Truck.TRUCKS[d.id].duplicate(true)
	ok("taking it in again says it is there already", "already" in VehicleFiles.import_zip(r[0])); VehicleFiles.remove(d.id); ok("gone", not Truck.TRUCKS.has(d.id)); var w := VehicleFiles.import_zip(r[0]); a.erase("got"); var b: Dictionary = Truck.TRUCKS[d.id].duplicate(true) if Truck.TRUCKS.has(d.id) else {}; b.erase("got"); ok("and back, exactly the same", w == "" and str(a) == str(b), w); ok("marked as from somebody else", Truck.TRUCKS[d.id].got)
	d.mass = 1400; VehicleFiles.save(d); w = VehicleFiles.import_zip(r[0]); ok("a changed one is never overwritten", w == "" and Truck.TRUCKS[d.id].mass == 1400.0 and VehicleFiles.folders().size() == 2, w)
	var js := FileAccess.get_file_as_bytes("user://trucks/%s/truck.json" % d.id); DirAccess.make_dir_recursive_absolute(VehicleFiles.IN); var bad := []; var had := VehicleFiles.folders().size()
	for q in [["../truck.json"], ["/truck.json"], ["a/../../truck.json"], ["C:/truck.json"], ["a/b/truck.json"], ["..\\truck.json"], ["truck.json", "x/truck.json"], ["readme.txt"], ["big"], ["model"]]:
		var z := ZIPPacker.new(); var f := "user://bad.zip"; z.open(f)
		if q[0] == "big": z.start_file("truck.json"); var zero := PackedByteArray(); zero.resize(90000000); z.write_file(zero); z.close_file()
		elif q[0] == "model": var m := d.duplicate(true); m.erase("kit"); m.model = "gone.glb"; z.start_file("truck.json"); z.write_file(JSON.stringify(m).to_utf8_buffer()); z.close_file()
		else: for nm in q: z.start_file(nm); z.write_file(js); z.close_file()
		z.close(); w = VehicleFiles.import_zip(f)
		if w == "": bad.append(q)
	ok("nasty .zip files are refused", bad.is_empty() and VehicleFiles.folders().size() == had, str(bad)); FileAccess.open("user://bad.zip", FileAccess.WRITE).store_string("PK not really"); ok("and something that is no .zip", VehicleFiles.import_zip("user://bad.zip") != ""); DirAccess.remove_absolute("user://bad.zip")
	DirAccess.copy_absolute(ProjectSettings.globalize_path(r[0]), ProjectSettings.globalize_path(VehicleFiles.IN + "/present.zip")); VehicleFiles.remove(d.id); ed.enter(); ok("the import folder is noticed", VehicleFiles.waiting() == ["present.zip"]); ed._take_waiting(); ok("and taken in with one button", Truck.TRUCKS.has(d.id) and VehicleFiles.waiting().is_empty(), ed.note); ed.leave(); clean()
## Deleting a truck somebody owns, drives and has parked outside.
func gone() -> void:
	main.new_game(); main.save.money = 30000; var d := VehiclePresets.make(2); VehicleFiles.save(d); var e := VehiclePresets.make(3); VehicleFiles.save(e); var m: Menu = main.menu; main.play(); m.page = ""; m.show_garage(); GaragePage.part = 1; m.show_garage(); ok("the garage leads to your own trucks", m._buttons().any(func(b): return b.text.begins_with("Your own and Workshop trucks"))); VehicleGarage.show(m)
	var mine := m._buttons().filter(func(b): return "[Own build]" in MenuKit.words(b)); ok("they are marked, with a price", mine.size() == 2 and "$" in MenuKit.words(mine[0]), str(mine.map(MenuKit.words)))
	for b in mine: if b.text.begins_with(d.name): b.pressed.emit(); break
	ok("one can be bought and driven", main.save.truck == d.id and main.truck.id == d.id and int(main.save.money) == 30000 - int(d.price) and main.save.owned.has(d.id)); main.save.owned.append(e.id); main.net.haul.leave_it = true; main.net.haul.pick(e.id); main.save.truck = e.id; main.respawn_truck(true); ok("and another one parked outside", main.net.haul.parked != null and main.net.haul.parked.id == d.id); m.show_garage(); m.show_log(); Logbook.show(m); main.store(); var text := FileAccess.get_file_as_string(main.path(0))
	m.show_pause(); ed.enter(); VehicleFiles.remove(d.id); VehicleFiles.remove(e.id); ed.leave(); ok("deleting both leaves you in the first truck", main.save.truck == "ridgeback" and main.truck.id == "ridgeback" and main.net.haul.parked == null and m.page == "tools"); await frames(10)
	var f := FileAccess.open(main.path(0), FileAccess.WRITE); f.store_string(text); f.close(); main.open_slot(0); await frames(5); ok("a save that drove it still opens", main.save.truck == "ridgeback" and main.truck.id == "ridgeback" and int(main.save.money) == 30000 - int(d.price)); m.show_saves(); m.show_log(); m.show_garage(); main.store(); VehicleFiles.save(e); f = FileAccess.open(main.path(0), FileAccess.WRITE); f.store_string(text); f.close(); main.open_slot(0); ok("and when the truck is back, so is everything", main.save.truck == e.id and main.truck.id == e.id and main.save.owned.has(e.id))
	m.show_pause(); ed.enter(); ed.open(e.id); ed.put("mass", 2000.0); ed.save(); ed.back(); ed.back(); ok("changing the truck you drive changes it at once", main.truck.spec.mass == 2000.0 and main.truck.mass == 2000.0, "%s %s" % [ed.mode, main.truck.mass]); VehicleFiles.set_on(e.id, false); VehicleFiles.settle(main); ok("switched off is like gone, but it stays in the editor", main.truck.id == "ridgeback" and VehicleFiles.all().size() == 1); main.new_game(); DirAccess.remove_absolute(main.path(0)); clean(); back_to_title()
## What friends see.
func share() -> void:
	var d := VehiclePresets.make(3); VehicleFiles.save(d); var card := VehicleShare.card(d.id); var a: Dictionary = Truck.TRUCKS[d.id]; ok("a kit truck fits on a small card", card.length() > 100 and card.length() < 3000, "%d letters" % card.length()); ok("our own trucks need none", VehicleShare.card("xj") == ""); VehicleFiles.remove(d.id); var id := VehicleShare.take(d.id, card); var b: Dictionary = Truck.TRUCKS[id]
	ok("a friend without it sees the very same truck", id.begins_with("guest_") and str(b.kit) == str(a.kit) and b.mass == a.mass and b.base == a.base); var g := Truck.new(); g.freeze = true; add_child(g); g.setup(main, id, {"winch": 1}, Color.RED, 0.2); ok("and it can be built", g.id == id and g.wheels.size() == 4); g.free(); ok("asking twice makes one", VehicleShare.take(d.id, card) == id); ok("it is not in the garage", not id in VehicleGarage.own() and not id in VehicleFiles.game)
	ed.enter(); var f := "user://m.glb"; model(f); ed.new_from_model(f); ed.save(); var mid: String = ed.d.id; ed.leave(); a = Truck.TRUCKS[mid]; card = VehicleShare.card(mid); var o := VehicleNumbers.of(a); id = VehicleShare.take("nope", card); b = Truck.TRUCKS[id]; var q := VehicleNumbers.of(b); ok("one with its own model gets a stand-in of the right size", b.kind == "kit" and absf(o.long - q.long) < 0.35 and absf(o.wide - q.wide) < 0.15 and absf(o.top - q.top) < 0.35 and b.radius == a.radius and b.mass == a.mass, "%.2f x %.2f x %.2f and %.2f x %.2f x %.2f" % [o.long, o.wide, o.top, q.long, q.wide, q.top])
	var odd := []
	for x in ["", "{", "[1]", "{}", card.replace("mass", "moss"), "x".repeat(9000), JSON.stringify({"model": "../../a.glb"}), JSON.stringify({"kit": 5}), 7, null, {"kit": 1}]: if not Truck.TRUCKS.has(VehicleShare.take("nope", x)) or VehicleShare.take("nope", x).begins_with("guest"): odd.append(x)
	ok("odd cards give an ordinary truck", odd.is_empty(), str(odd)); ok("what net.gd does today with an unknown truck: the first one, no error", Net.clean({"truck": "nope_1234", "name": "A"}).truck == "ridgeback"); DirAccess.remove_absolute(f); clean()
	for k in Truck.TRUCKS.keys(): if str(k).begins_with("guest_"): Truck.TRUCKS.erase(k)
## All of it with a pretend controller.
func pad() -> void:
	var m: Menu = main.menu; var tap := func(b: int) -> void:
		for down in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; e.pressure = float(down); Input.parse_input_event(e); await frames(3)
	var focus := func() -> Control: return get_viewport().gui_get_focus_owner()
	m.show_title(); await frames(4)
	for i in 9: if not (focus.call() is Button and focus.call().text == "Tools"): await tap.call(JOY_BUTTON_DPAD_DOWN)
	await tap.call(JOY_BUTTON_A)
	for i in 12: if not (focus.call() is Button and focus.call().text == "Vehicle editor"): await tap.call(JOY_BUTTON_DPAD_DOWN)
	await tap.call(JOY_BUTTON_A); ok("from the title into the vehicle editor", ed.mode == "list" and m.page == "vehicles"); await tap.call(JOY_BUTTON_A); ok("A opens New truck", ed.mode == "new"); await tap.call(JOY_BUTTON_DPAD_DOWN); await tap.call(JOY_BUTTON_A); ok("down and A starts the second kit", ed.mode == "edit" and ed.d.name == "My crew hauler", str(ed.d.get("name"))); ok("the first line has the focus", focus.call() is VehicleRow)
	for i in 2: await tap.call(JOY_BUTTON_DPAD_DOWN)
	var r: VehicleRow = focus.call(); var v0 := r.value; await tap.call(JOY_BUTTON_DPAD_RIGHT); await frames(2); ok("right moves the slider", r.value > v0 and ed.value(r.path) > v0, "%s %.2f to %.2f" % [r.path, v0, r.value]); var e2 := InputEventJoypadButton.new(); e2.button_index = JOY_BUTTON_DPAD_RIGHT; e2.pressed = true; Input.parse_input_event(e2); await frames(70); e2 = e2.duplicate(); e2.pressed = false; Input.parse_input_event(e2); await frames(3); ok("holding it goes on", r.value > v0 + r.step * 4.0, "%.2f" % r.value)
	await tap.call(JOY_BUTTON_X); await frames(2); ok("X puts it back", absf(ed.value(r.path) - v0) < 0.001); await tap.call(JOY_BUTTON_Y); ok("Y is undo", ed.value(r.path) > v0); await tap.call(JOY_BUTTON_BACK); ok("Back is redo", absf(ed.value(r.path) - v0) < 0.001); await tap.call(JOY_BUTTON_RIGHT_SHOULDER); ok("RB turns the page", ed.page == "Parts" and focus.call() is VehicleRow); await tap.call(JOY_BUTTON_LEFT_SHOULDER); await tap.call(JOY_BUTTON_LEFT_SHOULDER); ok("LB goes round to the last one", ed.page == "Name", ed.page)
	for page in ed.pages.names():
		ed.page = page; ed._focus = ""; ed.show_edit(); await frames(3); var all: Array = m.holder.find_children("*", "Control", true, false).filter(func(c): return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is Button and c.disabled) and not c is ScrollContainer and not c is ScrollBar); var seen := {focus.call(): true}; var todo := seen.keys()
		while todo.size() > 0:
			var c: Control = todo.pop_back()
			for side in ([0, 1, 2, 3] if not c is VehicleRow else [1, 3]): var o := c.find_valid_focus_neighbor(side); if o and not seen.has(o): seen[o] = true; todo.append(o)
		var miss := all.filter(func(c): return not seen.has(c)); ok("everything on %s can be reached" % page, miss.is_empty(), "%d  %s" % [all.size(), str(miss.map(func(c): return c.get("text")))])
	ed.page = "Shape"; ed.show_edit(); var yaw := ed.yaw; var mo := InputEventJoypadMotion.new(); mo.axis = JOY_AXIS_RIGHT_X; mo.axis_value = 1.0; Input.parse_input_event(mo); await frames(20); mo = mo.duplicate(); mo.axis_value = 0.0; Input.parse_input_event(mo); await frames(2); ok("the right stick looks around", absf(ed.yaw - yaw) > 0.2)
	await tap.call(JOY_BUTTON_START); ok("Start begins the test drive", ed.mode == "test" and main.state == "test"); await steps(60); var gas := InputEventJoypadMotion.new(); gas.axis = JOY_AXIS_TRIGGER_RIGHT; gas.axis_value = 0.8; Input.parse_input_event(gas); var p: Vector3 = main.truck.global_position; await steps(240); gas = gas.duplicate(); gas.axis_value = 0.0; Input.parse_input_event(gas); ok("the trigger drives", main.truck.global_position.distance_to(p) > 3.0, "%.1f m" % main.truck.global_position.distance_to(p)); await tap.call(JOY_BUTTON_DPAD_RIGHT); ok("D-pad right goes to the hill", ed.lane == 1); await tap.call(JOY_BUTTON_DPAD_LEFT); ok("and left goes back", ed.lane == 0 and ed.mode == "test"); await tap.call(JOY_BUTTON_START); ok("Start brings the editor back", ed.mode == "edit" and main.state == "title" and m.page == "vehicles")
	await tap.call(JOY_BUTTON_B); ok("B asks about saving", ed.mode == "ask"); await tap.call(JOY_BUTTON_A); ok("A saves it", ed.mode == "list" and VehicleFiles.folders().size() == 1, str(VehicleFiles.folders())); await tap.call(JOY_BUTTON_B); ok("B goes back to Tools", m.page == "tools" and ed.mode == ""); await tap.call(JOY_BUTTON_B); ok("and to the title", m.page == "title"); clean()
## A kit truck and a truck with its own model, each with a trailer behind it and a load in the back.
func tow() -> void:
	main.new_game(); var h: Haul = main.net.haul; ed.enter(); model("user://t.glb"); ed.new_from_model("user://t.glb"); ed.save(); var a: String = ed.d.id; ed.leave(); var e := VehiclePresets.make(1); VehicleFiles.save(e); DirAccess.remove_absolute("user://t.glb"); main.menu._go(); bot.active = true; main.save.trailers = ["car_hauler"]
	for id in [e.id, a]:
		main.save.truck = id; main.respawn_truck(true); var t: Truck = main.truck; t.fuel = 1.0; t.handbrake = false; t.place(Vector3(30, main.world.height(30, -118) + 1.0, -118), -PI * 0.5); await steps(120)
		if h.mine == null: h.bring_out("car_hauler")
		if h.mine == null: ok("there is a trailer", false); return
		h.mine.follow(t); await steps(200); var p := t.global_position; t.mode = 1; for k in 600: t.throttle = 0.6 if t.speed() < 6.0 else 0.0; await get_tree().physics_frame
		t.throttle = 0.0; var far := h.mine.global_position.distance_to(t.global_position); ok("%s pulls a trailer" % t.spec.name, h.mine.tow == t and t.global_position.distance_to(p) > 12.0 and far < 9.0 and t.global_basis.y.y > 0.85, "%.0f m, trailer %.1f m behind" % [t.global_position.distance_to(p), far]); h.mine.unhitch()
	main.save.up = {}; ed.enter(); ed.open(a); for k in ["winch", "lights", "snorkel"]: ed.put("comes_with/" + k, 1.0)
	ed.put("comes_with/armor", 2.0); ed.apply(); ok("upgrades show on a player's own model", ed.truck.body_node.find_children("*", "MeshInstance3D", true, false).size() > 20 and sound_body() == "", "%d" % ed.truck.body_node.find_children("*", "MeshInstance3D", true, false).size()); ed.leave(); main.new_game(); DirAccess.remove_absolute(main.path(0)); clean(); back_to_title()
## The same with a real window, counted by the shader files the graphics card writes: -- --vehedit --only=late (not with --headless; slow)
func late() -> void:
	if DisplayServer.get_name() == "headless": ok("late needs a window", false); return
	model("user://w.glb"); main.warm = Warmup.new(); main.warm.main = main; main.add_child(main.warm); await main.warm.run(); var pt := PerfTest.new(); pt._files("user://shader_cache", pt._cache); print("  %d shader files after the loading screen" % pt._cache.size())
	main.menu._go(); bot.active = true; await frames(8); pt.fresh("start"); main.menu.show_pause(); ed.enter(); await frames(4); pt.fresh("the list")
	for i in VehiclePresets.ALL.size(): ed.is_new = true; ed.begin(VehiclePresets.make(i)); await frames(3); pt.fresh("kit %d" % i)
	for page in ["Weight", "Places", "Wheels"]: ed.page = page; ed._focus = "headlamp/1" if page == "Places" else ""; ed.show_edit(); await frames(5); pt.fresh(page)
	ed.new_from_model("user://w.glb"); ed.page = "Model"; ed.show_edit(); await frames(4); pt.fresh("an own model"); ed.test(); await frames(8); pt.fresh("test drive"); ed.go_to(5); main.truck.lights_on = true; await frames(6); pt.fresh("lights"); ed.end_test(); await frames(3); ed.leave(); await frames(3); pt.fresh("back"); DirAccess.remove_absolute("user://w.glb")
	ok("nothing is prepared late", pt.late.is_empty(), str(pt.late)); pt.free()
## Nothing the editor can bring in may be new to the graphics card later on.
func warm() -> void:
	var known := {}; var see := func(n: Node, into: Dictionary) -> void:
		for g in n.find_children("*", "MeshInstance3D", true, false):
			if g.mesh: for i in g.mesh.get_surface_count(): var x: Material = g.material_override if g.material_override else g.get_surface_override_material(i) if g.get_surface_override_material(i) else g.mesh.surface_get_material(i); if x: into[Warmup.look(x)] = true
	var stage := Node3D.new(); main.add_child(stage); for n in [VehicleGlb.samples(), VehicleShare.sample(stage, main)]: see.call(n, known); n.free()
	stage.free(); see.call(main, known); for k in ["stone", "log"]: known["res://shaders/%s.gdshader" % k] = true      # warmup.gd has these by name
	var new := {}; ed.enter()
	for i in VehiclePresets.ALL.size(): ed.is_new = true; ed.begin(VehiclePresets.make(i)); ed.page = "Weight"; ed._mark(); see.call(ed, new)
	model("user://w.glb"); ed.new_from_model("user://w.glb"); see.call(ed, new); ed.leave(); DirAccess.remove_absolute("user://w.glb"); var odd := new.keys().filter(func(k): return not known.has(k)); ok("the loading screen has drawn every kind of material the editor uses", odd.is_empty(), "%d kinds, %d new %s" % [new.size(), odd.size(), str(odd).left(300)]); clean()

## Two players, each in a truck the other does not have: -- --vehnet=host, and -- --vehnet=127.0.0.1:7777 with its own XDG_DATA_HOME. Needs the hook in net.gd (trucks/README.md).
func duo() -> void:
	await frames(3); main.jobs.quiet = true; var host: bool = bot.arg("vehnet") == "host"; clean()
	if host: var d := VehiclePresets.make(3); d.name = "Host crawler"; VehicleFiles.save(d); main.save.truck = d.id
	else: model("user://guest.glb"); ed = main.vehedit; ed.enter(); ed.new_from_model("user://guest.glb"); ed.d.name = "Guest model"; ed.save(); main.save.truck = ed.d.id; ed.leave()
	main.save.owned.append(main.save.truck); main.respawn_truck(true); main.menu._go(); bot.active = true
	if host: main.net.host()
	else: main.net.join(bot.arg("vehnet"))
	ok("together", await bot.until(func(): return main.net.on and main.net.ghosts.size() == 1, 40.0)); await steps(240); var g: Truck = main.net.ghosts.values()[0]; var n := VehicleNumbers.of(g.spec)
	if host: ok("the host sees a stand-in of the right size for the guest's own model", g.spec.name == "Guest model" and g.spec.kind == "kit" and absf(n.long - 4.14) < 0.4 and g.radius < 0.43, "%s %s %.2f" % [g.id, g.spec.name, n.long])
	else: ok("the guest sees the host's kit truck as it is", g.spec.name == "Host crawler" and g.spec.kind == "kit" and g.spec.kit.body == 3, "%s %s" % [g.id, g.spec.name])
	main.menu.show_together(); ok("the list of players shows both", main.net.players.values().all(func(p): return Truck.TRUCKS.has(p.truck))); main.menu._go(); await steps(600); main.net.leave(); ok("and back alone", main.net.ghosts.is_empty() and main.truck.spec.has("own")); print("VEHNET DONE ", fails, " failed"); get_tree().quit(int(fails > 0))

func pictures(dir: String) -> void:
	RenderingServer.render_loop_enabled = false; await frames(3); ed = main.vehedit; var only := bot.arg("only"); main.settings.fuel = false; main.jobs.quiet = true      # only the pictures are drawn, not the waiting in between
	var want := func(nm: String) -> bool: return only == "" or nm in only.split(",")
	var snap := func(nm: String) -> void: await frames(4); RenderingServer.render_loop_enabled = true; await frames(2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); print("shot ", nm); RenderingServer.render_loop_enabled = false
	for i in [2, 3, 6]: var d := VehiclePresets.make(i); VehicleFiles.save(d); VehicleFiles.keep_start(d)
	if want.call("title"): await snap.call("title")
	ed.enter(); await frames(20)
	if want.call("list"): await snap.call("list")
	ed.show_new(); await frames(10)
	if want.call("new"): await snap.call("new")
	ed.is_new = true; ed.begin(VehiclePresets.make(0)); print("MODE ", ed.mode, " ", ed.note); ed.yaw = 3.85; await frames(10)
	for q in [["Shape", "kit/hood"], ["Parts", "kit/fender"], ["Colors", "kit/second"], ["Wheels", "travel"], ["Engine", "torque"], ["Weight", "weight_height"], ["Places", "headlamp/1"], ["Fitted", ""], ["Name", ""]]:
		if not want.call(q[0].to_lower()): continue
		ed.page = q[0]; ed._focus = q[1]; ed.show_edit(); ed._raise = 0.42 if q[0] == "Wheels" else 0.0; await frames(12); await snap.call("edit_" + q[0].to_lower())
	if want.call("tippy"): ed.put("weight_height", 0.75); ed.put("track", 1.35); ed.page = "Weight"; ed.show_edit(); ed.yaw = 3.14; await frames(20); await snap.call("edit_tippy"); ed.undo(); ed.undo()
	if want.call("ask"): ed.back(); await snap.call("ask"); ed.back()
	if want.call("model"): model("user://Lake truck.glb"); ed.new_from_model("user://Lake truck.glb"); ed.page = "Model"; ed.show_edit(); for r in ed.rows: if r.path.begins_with("piece/Wheel_FL"): r.grab_focus()
	if want.call("model"): ed.yaw = 3.9; await frames(8); await snap.call("model"); ed._drop_unsaved(); ed.is_new = true; ed.begin(VehiclePresets.make(0))
	if want.call("copy"): ed.is_new = true; ed.begin(VehicleFiles.copy_of("xj")); await frames(8); await snap.call("copy"); ed.is_new = true; ed.begin(VehiclePresets.make(0))
	if want.call("test"):
		ed.test(); await steps(70); await snap.call("test_start")
		for i in range(1, 6): ed.go_to(i); main.cam_yaw = 0.7; main.cam_idle = -20.0; await steps(110); await snap.call("test_%d" % i)
		ed.end_test(); await frames(5)
	for i in VehiclePresets.ALL.size():
		if not want.call("kits") and not want.call("kit%d" % i): continue
		ed.is_new = true; ed.begin(VehiclePresets.make(i)); ed.page = "Shape"; ed.show_edit(); menu_off(); ed.yaw = [3.85, 2.45, 0.75, 3.9, 0.7, 3.8, 0.9, 3.8][i]; ed.pitch = 0.16; await frames(12); await snap.call("kit_%d" % i)
	if want.call("garage"): ed.leave(); main.play(); main.save.money = 9000; main.menu.show_garage(); await snap.call("garage"); VehicleGarage.show(main.menu); await snap.call("garage_own")
	get_tree().quit()
func menu_off() -> void: for c in main.menu.holder.get_children(): c.visible = false
