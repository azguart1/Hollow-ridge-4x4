class_name LeafTest
extends SideTest
## Leaf springs and solid axles. --leaf=test checks them. --leaf=FOLDER [--rigs=] takes pictures of every truck standing, crossed up, pushed up and hanging, with the body as glass and without.
func run(what: String) -> void:
	await wait(5); main.menu._go(); bot.active = true; main.settings.fuel = false; main.jobs.quiet = true; main.jobs.board.clear()
	if what == "test": await check()
	elif what == "planted": await planted()
	else: await pictures(what)
	get_tree().quit()
func _ids() -> Array: return Array(bot.arg("rigs").split(",")) if bot.arg("rigs") != "" else Truck.TRUCKS.keys()
func pictures(dir: String) -> void:
	await wait(60); var g: float = main.world.height(60.0, 100.0); main.hud.visible = false; main.hud.modulate.a = 0.0 if main.hud is CanvasItem else 1.0; var cam: Camera3D = main.cam
	for id in _ids():
		for all in ([true] if bot.arg("stock") == "" else [false, true]):
			var up := {}; for u in Truck.UPGRADES: up[u] = Truck.UPGRADES[u].costs.size() if all else 0
			var t := Truck.new(); t.freeze = true; main.add_child(t); t.setup(null, id, up, main.PAINTS[Truck.TRUCKS[id].paint], 0.0); var sheet := Image.create(1600, 1350, false, Image.FORMAT_RGB8); var n := 0; var T := t.travel
			for v in [["stand", [0.58, 0.58, 0.58, 0.58], 0.35, 0.05, true], ["crossed", [0.1, 1.1, 1.1, 0.1], 0.35, 0.05, true], ["crossed", [0.1, 1.1, 1.1, 0.1], 2.75, 0.02, true], ["up", [0.05, 0.05, 0.05, 0.05], 1.5, 0.0, true], ["down", [1.0, 1.0, 1.0, 1.0], 1.5, 0.0, true], ["crossed", [0.1, 1.1, 1.1, 0.1], 0.6, 0.12, false]]:
				for i in 4: t.wheels[i].length = v[1][i] * T
				t.see_through(v[4]); t.global_transform = Transform3D(Basis(), Vector3(60, g + 1.9, 100)); var p := t.global_position + Vector3(0, -0.35, 0); var far := 4.6
				main.set_process(false); main.set_physics_process(false); cam.fov = 48.0; cam.global_position = p + Vector3(sin(v[2]) * cos(v[3]), sin(v[3]), cos(v[2]) * cos(v[3])) * far; cam.look_at(p)
				for k in 4: await get_tree().process_frame
				await RenderingServer.frame_post_draw; var pic := get_viewport().get_texture().get_image(); pic.convert(Image.FORMAT_RGB8); pic.resize(800, 450, Image.INTERPOLATE_BILINEAR); sheet.blit_rect(pic, Rect2i(0, 0, 800, 450), Vector2i(n % 2 * 800, n / 2 * 450)); n += 1
			sheet.save_jpg("%s/%s%s.jpg" % [dir, id, "" if all else "_stock"], 0.9); print("LEAF ", id); t.free()
	print("LEAF DONE")
## How much of the way over the twisters all four tires are on the ground, and at least three. Also runs on the version before this one.
func planted() -> void:
	await wait(60); var Y := RockYard.open
	for id in ["ridgeback", "xj", "yj"]:
		for k in [41, 42]:
			Y.drive(id, true); Y.to_row(k); await wait(70); var t: Truck = main.truck; t.mode = 2; var clock := 0.0; var n := [0, 0, 0, 0, 0]; var body := 0.0
			while clock < 30.0:
				clock += 1.0 / 120.0; var q := RockYard.in_row(k, t.global_position); if q.y > RockYard.goal(k) or t.global_basis.y.y < 0.2: break
				var aim := RockYard.spot(k, 0.0, q.y + 5.0); var loc := t.global_transform.affine_inverse() * Vector3(aim.x, t.global_position.y, aim.y); t.brake = 0.0; t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1); t.crawl = 1.2; t.throttle = 0.6
				if q.y > 1.5 and q.y < 12.0: n[t.wheels.filter(func(w): return w.grounded and w.load > 200.0).size()] += 1; body = maxf(body, absf(rad_to_deg(asin(t.global_basis.x.y))))
				await get_tree().physics_frame
			idle(); t.crawl = 0.0; var all: float = maxf(n[0] + n[1] + n[2] + n[3] + n[4], 1); print("PLANTED %s row %d: four %.0f%%, three %.0f%%, fewer %.0f%%, body leans up to %.0f, %.0f s" % [id, k + 1, n[4] / all * 100, n[3] / all * 100, (n[0] + n[1] + n[2]) / all * 100, body, clock])
func check() -> void:
	await wait(60); var g: float = main.world.height(60.0, 100.0)
	for id in Truck.TRUCKS:
		var t: Truck = null; var soft := []
		for up in [false, true]:
			if t: t.free()
			t = Truck.new(); t.freeze = true; main.add_child(t); var u := {}; for k in Truck.UPGRADES: u[k] = Truck.UPGRADES[k].costs.size() if up else 0
			t.setup(null, id, u, Color.RED, 0.0); t.global_position = Vector3(60, g + 3, 100); soft.append(t.tilt_k / t.spring); var bad := 0.0; var gone := 0.0
			for pose in [[0.58, 0.58], [0.0, 1.3], [1.3, 0.0], [1.0, 1.0], [0.0, 0.0]]:
				for i in 4: t.wheels[i].length = pose[(i + i / 2) % 2] * t.travel
				t._hang(); t._process(0.016)
				for d in t.leafs.packs:
					var m: ShaderMaterial = d.pack.material_override; var h: float = m.get_shader_parameter("arch"); var c: float = m.get_shader_parameter("chord"); var a: Vector3 = d.pack.position; var front := a + Vector3(m.get_shader_parameter("across"), h, -c * 0.5); var back := a + Vector3(m.get_shader_parameter("across"), h + float(m.get_shader_parameter("tip")), c * 0.5)
					bad = maxf(bad, front.distance_to(d.eye)); bad = maxf(bad, back.distance_to(d.link.transform * Vector3(0, -Leafs.LINK, 0)))
				for i in 4: gone = maxf(gone, absf(t.wheels[i].hub().x) - absf(t.wheels[i].home.x))
			if bad > 0.006 or gone > 0.001 or t.leafs.packs.size() != 4 or t.axles.size() != 2: ok("%s: both ends of every leaf stay on their bolts" % id, false, "%.3f %.3f" % [bad, gone])
		ok("%s: four packs on two solid axles, softer with a lift" % id, soft[1] <= soft[0] and t.leafs.packs.size() == 4, "%.2f %.2f" % soft)
		var eq: float = t._balance(0.1 * t.travel); ok("%s: one end up pushes the other down" % id, eq > t.travel * 1.03, "%.2f of its travel" % (eq / t.travel)); t.free()
	main.truck.freeze = false; RockYard.open.drive("ridgeback", true); await wait(200); var T: Truck = main.truck; var sum := 0.0; for w in T.wheels: sum += w.load
	ok("standing still the springs carry the truck and it stands as high as before", absf(sum / (T.mass * 9.81) - 1.0) < 0.04 and absf(T.wheels[0].length / T.travel - 0.58) < 0.12, "%.2f of its weight, %.2f" % [sum / (T.mass * 9.81), T.wheels[0].length / T.travel])
	RockYard.open.glassy(); ok("the body turns to glass, and stays that way in the next truck", T.body_node.find_children("*", "MeshInstance3D", true, false)[0].material_override == Truck.glass()); RockYard.open.drive("yj", true); await wait(10); ok("also there", main.truck.xray); RockYard.open.glassy(); ok("and back", not main.truck.xray and main.truck.body_node.find_children("*", "MeshInstance3D", true, false)[0].material_override == null)
	print("LEAF DONE")
