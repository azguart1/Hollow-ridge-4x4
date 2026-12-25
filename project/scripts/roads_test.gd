class_name RoadsTest
extends Node
## The road editor: -- --bigroads=test draws with a pretend mouse and keyboard. -- --bigroads=FOLDER saves pictures (without --headless).
## --file=PATH opens that drawing too, one saved by the page Draw_roads.html.
var main
var ed: RoadEditor
var bad := 0
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func frames(k := 2) -> void: for i in k: await get_tree().process_frame
func at(x: float, z: float) -> Vector2: return ed.on_screen(x, z)
func button(p: Vector2, b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = p; e.global_position = p; e.button_mask = (1 << (b - 1)) if down else 0; get_viewport().push_input(e, true)
var _held := 0
var _pos := Vector2.ZERO
func to(p: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = p; e.global_position = p; e.relative = p - _pos; e.button_mask = _held; _pos = p; get_viewport().push_input(e, true)
func click(p: Vector2) -> void: to(p); button(p, MOUSE_BUTTON_LEFT, true); button(p, MOUSE_BUTTON_LEFT, false); await frames(1)
func drag(a: Vector2, b: Vector2, which := MOUSE_BUTTON_LEFT, bend := 0.0) -> void:
	to(a); button(a, which, true); _held = 1 << (which - 1)
	for i in range(1, 31): var t := i / 30.0; to(a.lerp(b, t) + (b - a).orthogonal().normalized() * sin(t * PI) * bend); if i % 10 == 0: await frames(1)
	_held = 0; button(b, which, false); await frames(1)
func key(k: Key, ctrl := false) -> void:
	for d in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; e.ctrl_pressed = ctrl; get_viewport().push_input(e, true)
	await frames(1)
func press(s: String) -> bool:
	for b in ed.sheet.find_children("*", "Button", true, false):
		if b.text == s and b.is_visible_in_tree() and not b.disabled: await click(b.get_global_rect().get_center()); return true
	print("no button ", s); return false
func arg(k: String) -> String: return TestDriver.option(k)
## The roads that are cut in are lines in the editor too, and come in only once.
func main_roads() -> void:
	await frames(3); var L: Array = ed.plan.lines; var n := L.size(); ok("the main roads are there as lines", n >= 30 and n == main.world.info.roads.size(), "%d" % n)
	await ed.open(); await key(KEY_4); await click(at(-470, 170)); await click(at(-600, 100)); await key(KEY_ENTER); ok("a trail next to them", ed.plan.lines.size() == n + 1 and ed.plan.lines[-1].kind == "trail")
	ed.gone(ed.plan.lines[0]); ed._main_roads(); ok("one that was deleted stays deleted", ed.plan.lines.size() == n)
	FileAccess.open(RoadEditor.SEEN, FileAccess.WRITE).store_string("older"); ed._main_roads(); ok("a new set comes in and leaves our trails alone", ed.plan.lines.size() == n + 1 and ed.plan.lines.filter(func(l): return l.kind == "trail").size() == 1); var again := RoadPlan.new(main.world); ok("and the file holds all of it", again.take(ed.plan.text()) and again.lines.size() == n + 1)
	ed.to_menu(); main.menu._go(); await frames(3); var good := 0; var all := 0      # the dev tools here
	for w in [0, 2]:
		for q in DevTools.spots(main, w):
			for g in q.go:
				DevTools.jump(main, g[1], g[2])
				for k in 30: await get_tree().physics_frame
				all += 1; good += int(flat(main.truck.global_position, g[1]) < 160.0 and main.truck.global_basis.y.y > 0.7)
	ok("dev tools go to every road and region", all > 80 and good == all, "%d of %d" % [good, all]); main.menu.show_dev(); main.menu.back(); main.menu.show_map(); main.menu.map_rect.jumping = true; main.menu.map_rect.mark(Vector2(0.5, 0.5)); ok("and to a spot on its map", flat(main.truck.global_position, Vector3.ZERO) < 160.0); main.menu.show_pause(); main.menu.back()
	print("ROADS MAIN DONE %d bad" % bad); get_tree().quit(int(bad > 0))
## A trail drawn by driving it.
func _to(p: Vector2, limit := 25.0) -> bool:      # drives there, or says that it could not
	var t: Truck = main.truck; var left := limit
	while left > 0.0:
		await get_tree().physics_frame; left -= 1.0 / 120.0; var loc: Vector3 = t.global_transform.affine_inverse() * Vector3(p.x, t.global_position.y, p.y); t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.0, -1, 1); t.throttle = 0.6 if t.speed() < 7.0 else 0.0; t.brake = 0.0; t.handbrake = false; t.damage = 0.0
		if Vector2(t.global_position.x, t.global_position.z).distance_to(p) < 4.0: return true
	return false
func _phys(n: int) -> void: for k in n: await get_tree().physics_frame
func _halt() -> void: main.truck.throttle = 0.0; main.truck.brake = 0.0; main.truck.handbrake = true; await _phys(90)
func penned() -> void:
	ed.plan.take(FileAccess.get_file_as_string(main.world.folder + "/main_roads.json")); ed._back_to(ed.plan.state()); ed.undo_.clear(); var P := ed.plan; var pen: TrailPen = main.pen; var m: Menu = main.menu; m._go(); main.bot.active = true; var n := P.lines.size(); await frames(3)
	var o := Vector2(-300, 420); main.look.jump(o.x, o.y); await _phys(200)
	o = Vector2(main.truck.global_position.x, main.truck.global_position.z); main._key(KEY_P); ok("P starts a trail", pen.on() and P.lines.size() == n + 1); var way := [o + Vector2(40, -8), o + Vector2(80, 24), o + Vector2(80, 80), o + Vector2(30, 110)]
	for q in way: var there := await _to(q); if not there: ok("drove there", false, str(q))
	await _halt(); var before := pen._long(); ok("the trail follows the truck", before > 120.0 and before < 320.0, "%.0f m, %d points" % [before, pen.line.points.size()]); var at_ := main.truck.global_position as Vector3
	main._key(KEY_R); await _phys(120)
	ok("R goes back and rubs that out", pen.on() and pen._long() < before - 20.0 and flat(main.truck.global_position, at_) > 15.0 and main.truck.global_basis.y.y > 0.8, "%.0f m, moved %.0f m" % [pen._long(), flat(main.truck.global_position, at_)])
	main._key(KEY_P); ok("P opens the page", m.page == "pen" and get_viewport().gui_get_focus_owner().text == "Finish the trail"); var low := 0.0; await frames(3)
	for b in m._buttons(): low = maxf(low, b.get_global_rect().end.y)
	ok("it fits the screen", low < 812.0, "%.0f" % low); var pressed := func(s: String):
		for b in m._buttons():
			if b.text == s: b.pressed.emit(); return
	pressed.call("Deep mud"); ok("a note where we are", P.notes.size() == 1 and P.notes[0].text == "Deep mud here" and not m.is_open() and pen.on() and Vector2(P.notes[0].x, P.notes[0].z).distance_to(Vector2(main.truck.global_position.x, main.truck.global_position.z)) < 1.0)
	main._key(KEY_P); pressed.call("Finish the trail"); var l: Dictionary = P.lines[-1]; ok("finished and kept, with few points", not pen.on() and P.lines.size() == n + 1 and l.kind == "trail" and l.points.size() < 30 and l.points.size() > 3 and SharePlan.count(P) == 1, "%s, %d points" % [l.kind, l.points.size()]); var off := 0.0; var c := RoadPlan.curve(l.points)
	for q in way.slice(0, 3):
		var best := 1e9
		for e in c: best = minf(best, e.distance_to(q))
		off = maxf(off, best)
	ok("and where we drove", off < 7.0, "%.1f m" % off)
	ok("written to the file", FileAccess.get_file_as_string(RoadEditor.AUTO).contains(l.id)); main.bot.active = false
	# joins a road, a second try leaves no loop, too short, towed away, thrown away
	var road: Array = P.lines[0].points; var r0 := Vector2(road[2][0], road[2][1]); main.look.jump(r0.x, r0.y); await _phys(200)
	pen.start(); var j := Vector2(pen.line.points[0][0], pen.line.points[0][1]); var rc := RoadPlan.curve(road); var near_ := 1e9
	for i in rc.size() - 1: near_ = minf(near_, RoadPlan.near(j, rc[i], rc[i + 1]).distance_to(j))
	ok("it starts on the road next to us", near_ < 1.0 or flat(main.truck.global_position, Vector3(r0.x, 0, r0.y)) > 14.0, "%.1f m" % near_); pen.finish(); ok("too short is not kept", P.lines.size() == n + 1 and not pen.on())
	pen.start(); var b0: Vector2 = pen._at
	for q in [[0, 0], [5, 0], [10, 0], [15, 0], [20, 0], [25, 0], [22, 3], [17, 3], [12, 2], [12, 6], [12, 12], [12, 20], [12, 30], [12, 40]]:
		var x: float = b0.x + q[0]; var z: float = b0.y + q[1]; main.truck.global_position = Vector3(x, main.world.height(x, z) + 1.0, z); main.truck.move_to = null; main.truck.freeze = true; await get_tree().physics_frame; await get_tree().physics_frame
	main.truck.freeze = false; ok("a second try replaces the first", pen._long() < 75.0, "%.0f m" % pen._long()); pen.throw(); ok("thrown away: all as before", P.lines.size() == n + 1 and P.lines[-1].id == l.id and not pen.on())
	pen.start()
	for q in 12:
		var x: float = pen._at.x + 4.0; var z: float = pen._at.y; main.truck.global_position = Vector3(x, main.world.height(x, z) + 1.0, z); main.truck.freeze = true; await get_tree().physics_frame; await get_tree().physics_frame
	main.truck.freeze = false; main.look.jump(0, 0); await get_tree().physics_frame; await get_tree().physics_frame; ok("teleporting ends it", not pen.on() and P.lines.size() == n + 2); pen.start(); await ed.open(); ok("so does the drawing screen", not pen.on() and ed.on); ed.undo(); ok("Undo there takes the last trail out", P.lines.size() <= n + 1, "%d" % (P.lines.size() - n)); ed.to_menu()
	# the controller
	# an evening's worth of trails, and a long one being driven: drawing it may not make the game stutter
	m._go(); for k in 40: P.lines.append({"id": "eve%d" % k, "kind": "trail", "name": "", "points": range(60).map(func(q): return [k * 60.0 - 1200.0 + 9.0 * sin(q * 0.7), q * 18.0 - 500.0])})
	for q in P.lines: ed._facts_of(q)
	pen.start(); for q in 330: pen.line.points.append([-1500.0 + q * 2.8, 800.0 + 40.0 * sin(q * 0.05)])
	ed._changed(pen.line); var worst_ := [1e9, 1e9]
	for q in 9:      # the best of nine: other programs may be busy
		pen.line.points.append([-560.0 + q * 3.0, 800.0]); var t0 := Time.get_ticks_usec(); ed._changed(pen.line); worst_[0] = minf(worst_[0], (Time.get_ticks_usec() - t0) / 1000.0); t0 = Time.get_ticks_usec(); pen.save_bit(); worst_[1] = minf(worst_[1], (Time.get_ticks_usec() - t0) / 1000.0)
	ok("drawing a long trail costs little on each step", worst_[0] < 8.0 and worst_[1] < 8.0, "%.1f ms for the line, %.1f ms to keep it" % worst_)
	pen._written(); pen.save_bit(); pen._written(); var gone_ := RoadPlan.new(main.world); gone_.take(ed.plan.text()); gone_.lines.pop_back(); ok("after a crash the trail comes back", TrailPen.bring_back(gone_) and gone_.lines[-1].id == pen.line.id and gone_.lines[-1].points.size() == pen.line.points.size())
	pen.finish(); ok("and only then", not FileAccess.file_exists(TrailPen.BIT)); pen.start(); for q in 12: pen.line.points.append([q * 3.0, 40.0 + q * 3.0])
	main._notification(NOTIFICATION_WM_CLOSE_REQUEST); var kept_ := RoadPlan.new(main.world); kept_.take(FileAccess.get_file_as_string(RoadEditor.AUTO)); ok("closing the window finishes the trail and keeps all of it", not pen.on() and Vector2(kept_.lines[-1].points[-1][0], kept_.lines[-1].points[-1][1]).distance_to(Vector2(33, 73)) < 15.0, str(kept_.lines[-1].points[-1])); P.lines = P.lines.filter(func(q): return not str(q.id).begins_with("eve")); m._open("title")
	m._go(); main.using_pad = true; var e_ := InputEventJoypadButton.new(); e_.button_index = JOY_BUTTON_DPAD_LEFT; e_.pressed = true; main._unhandled_input(e_); ok("D-pad left starts one", pen.on()); main._unhandled_input(e_); ok("and opens the page", m.page == "pen"); m.pad_button(JOY_BUTTON_B); ok("B goes on driving", not m.is_open() and pen.on()); main.to_title(); ok("the title ends it", not pen.on() and m.page == "title")
	print("ROADS PEN DONE %d bad" % bad); get_tree().quit(int(bad > 0))
## Two people draw, send, and end up with the same trails.
func sharing() -> void:
	await ed.open(); var P := ed.plan; var w: BigWorld = main.world; P.take(FileAccess.get_file_as_string(w.folder + "/main_roads.json")); ed._back_to(P.state()); ed.undo_.clear(); var n0 := P.lines.size()      # another check may have left a drawing here
	await press("Share"); ok("the window opens", ed._ask != null); await press("Copy as text, to paste in Discord or a message"); ok("nothing to send yet", ed.sent == "" and ed._asking.note.text.begins_with("There is nothing")); await press("Close"); ok("and closes", ed._ask == null)
	await key(KEY_4); await click(at(-470, 170)); await click(at(-600, 100)); await click(at(-700, 300)); await key(KEY_ENTER); await key(KEY_5); await click(at(700, -2400)); await click(at(900, -2300)); await key(KEY_ENTER); P.lines[-1].name = "Ben's climb é"; P.notes.append({"text": "deep mud here", "x": 10.0, "z": 20.0}); P.lines[2].points[1][0] += 9.0; var gone_id: String = P.lines[5].id; P.lines.remove_at(5); ed.keep()
	await press("Share"); ed._asking.box.text = "Ben"; await press("Copy as text, to paste in Discord or a message"); var code := ed.sent; ok("copied", code.begins_with("HRT1:") and code.ends_with(":END"), "%d letters" % code.length()); await press("Send on GitHub (needs a free account)"); ok("the web page has it filled in", ed.sent_to.length() < 6000 and ed.sent_to.contains(code.uri_encode()) and ed.sent_to.contains("Trails%20from%20Ben%20%282%29"), "%d letters" % ed.sent_to.length()); ok("the name is kept", main.settings.name == "Ben"); await press("Close")
	if arg("out") != "": FileAccess.open(arg("out"), FileAccess.WRITE).store_string("Hi!\n```\n%s\n```\nbye" % code)
	# the friend's side: his own drawing, another number
	var F := RoadPlan.new(w); F.take(FileAccess.get_file_as_string(w.folder + "/main_roads.json")); F.lines.append({"id": "mine1", "kind": "trail", "name": "My own", "points": [[0.0, 0.0], [50.0, 50.0]]}); var me_ := "ffffffffff"; var msg := "Ben: here you go\n> ```\n> %s\n%s\n> ```" % [code.left(40), code.substr(40)]; var d := SharePlan.unpack(msg)
	ok("found in a message with a line break in it", not d.is_empty() and d.by == "Ben"); var r := SharePlan.add(F, d, me_); ok("his trails come in", r.new == 2 and SharePlan.count(F) == 3 and F.notes.size() == 1, str(r)); var got = SharePlan._find(F.lines, P.lines[-1].id); ok("with name, kind, points and who drew it", got != null and got.name == "Ben's climb é" and got.kind == "climb" and got.by == "Ben" and JSON.stringify(got.points) == JSON.stringify(P.lines[-1].points), str(got))
	ok("a main road he moved moves here too", JSON.stringify(SharePlan._find(F.lines, P.lines[2].id).points) == JSON.stringify(P.lines[2].points) and r.changed == 1); r = SharePlan.add(F, d, me_); ok("twice does not double", r.new + r.changed + r.gone + r.marks == 0 and SharePlan.count(F) == 3, str(r))
	var kept := RoadPlan.new(w); kept.take(F.text()); ok("who drew it is kept in the file", SharePlan._find(kept.lines, got.id).by == "Ben" and not SharePlan._find(kept.lines, "mine1").has("who"))
	# he changes one and takes one out, and sends again; then ours goes back to him
	P.lines[-1].points[0][0] += 30.0; P.lines.remove_at(P.lines.size() - 2); P.notes.clear(); r = SharePlan.add(F, SharePlan.unpack(SharePlan.pack(P, SharePlan.me(), "Ben")), me_); ok("a new version replaces the old one", r.changed == 1 and r.gone == 1 and r.new == 0 and SharePlan.count(F) == 2 and F.notes.is_empty(), str(r))
	var back_ := SharePlan.pack(F, me_, "Sam"); await press("Share"); var before := P.state(); ed.add_text(back_); ok("and ours comes to him, his own stay his", ed._ask == null and SharePlan.count(P) == 2 and SharePlan._find(P.lines, "mine1").by == "Sam" and not SharePlan._find(P.lines, got.id).has("who")); ed.undo(); await frames(4); ok("Undo takes it back", _same(P.state(), before))
	# wrong things
	var state := P.state(); await press("Share"); var bads := ["", "hello", code.left(code.length() / 2), code.replace("HRT1:", "HRT1:9"), code.left(90) + "A" + code.substr(91) if code[90] != "A" else code.left(90) + "B" + code.substr(91), "HRT1:99999999:aaaaaaaa:AAAA:END", "HRT1:::" + ":END", "HRT1:5:aaaaaaaa:!!:END"]
	for b in bads:
		ed.add_text(b)
		if ed._ask == null or not _same(P.state(), state): ok("refuses " + b.left(30), false)
	ok("a damaged message does no harm", ed._ask != null and _same(P.state(), state) and ed._asking.note.text.begins_with("No whole")); await press("Close")
	var big := RoadPlan.new(w); big.take(FileAccess.get_file_as_string(w.folder + "/main_roads.json"))
	for k in 60:
		var pts := []
		for q in 40: pts.append([k * 40.0 - 1200.0 + randf() * 20.0, q * 25.0 - 500.0 + randf() * 9.0])
		big.lines.append({"id": "b%d" % k, "kind": "trail", "name": "Trail %d" % k, "points": pts})
	var c2 := SharePlan.pack(big, "aaaaaaaaaa", "Ben"); var u2 := SharePlan.link(c2, "Ben", 60); ok("60 long trails fit in one report, by pasting", c2.length() < 60000 and u2.length() < 1000 and u2.contains("Ctrl%2BV") and not SharePlan.fits(c2, "Ben", 60), "%d letters" % c2.length()); var B2 := RoadPlan.new(w); B2.take(FileAccess.get_file_as_string(w.folder + "/main_roads.json")); ok("and come back whole", SharePlan.add(B2, SharePlan.unpack(c2), me_).new == 60)
	for k in 60: P.lines.append({"id": "long%d" % k, "kind": "trail", "name": "Long \"%d\" <b> & \\ 山" % k, "points": range(400).map(func(q): return [snappedf(k * 60.0 - 1800.0 + randf() * 9.0, 0.1), snappedf(q * 9.0 - 1800.0 + randf() * 6.0, 0.1)])})
	await press("Share"); ed.sent_to = ""; await press("Send on GitHub (needs a free account)"); ok("far too long for GitHub is said, not sent", ed.sent_to == "" and "too much" in ed._asking.note.text, "%d letters" % ed.sent.length()); await press("Copy as text, to paste in Discord or a message"); var c3 := SharePlan.unpack(ed.sent); ok("as text it is whole, odd names too", not c3.is_empty() and "山" in c3.drawing and ed._asking.note.text.begins_with("Copied")); await press("Close"); for k in 60: P.lines.pop_back()
	ok("the pack list leaves whole maps out", MapPacks.list().all(func(p): return not str(p.id).begins_with("bigcountry")) and MapPacks.list().any(func(p): return p.id == "penny_loop")); ok("everything started from the main roads", n0 >= 30 and gone_id.begins_with("main"))
	print("ROADS SHARE DONE %d bad" % bad); get_tree().quit(int(bad > 0))
## A truck drives every road that is cut in: --bigroads=drive --from=A --to=B
func drive() -> void:
	var R: Array = main.world.info.roads; main.menu._go(); main.bot.active = true; var t: Truck = main.truck; await frames(3); var a_ := int(TestDriver.option("from")) if TestDriver.option("from") != "" else 0; var b_ := int(TestDriver.option("to")) if TestDriver.option("to") != "" else R.size() - 1
	for r in range(a_, b_ + 1):
		var p := PackedVector3Array(); for q in R[r].pts: p.append(Vector3(q[0], q[1], q[2]))
		var d := p[1] - p[0]; main.look.jump(p[0].x, p[0].z); await get_tree().physics_frame; t.place(p[0] + Vector3.UP * 1.1, atan2(-d.x, -d.z), main.world.normal(p[0].x, p[0].z)); t.mode = 1; t.handbrake = false; var i := 0; var still := 0.0; var help := []; var secs_ := 0.0; var lean := 1.0; var tip := Vector3.ZERO; await get_tree().physics_frame
		while i < p.size() - 2:
			await get_tree().physics_frame; secs_ += 1.0 / 120.0; var g := t.global_position; t.fuel = 1.0; t.damage = 0.0
			while i < p.size() - 2 and flat(p[i], g) < 7.0: i += 1
			while i < p.size() - 2 and flat(p[i + 1], g) < flat(p[i], g): i += 1
			var v := t.speed(); var k := mini(i + clampi(int(v / 5.0), 0, 3), p.size() - 1); var loc: Vector3 = t.global_transform.affine_inverse() * p[k]; t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1)
			var bend := 0.0; for e in range(i, mini(i + 7, p.size() - 2)): bend = maxf(bend, absf(Vector2(p[e + 1].x - p[e].x, p[e + 1].z - p[e].z).angle_to(Vector2(p[e + 2].x - p[e + 1].x, p[e + 2].z - p[e + 1].z))))
			var want := clampf(3.2 / maxf(bend, 0.12), 5.0, 18.0); t.throttle = clampf((want - v) * 0.5 + 0.15, 0, 1) if v < want else 0.0; t.brake = clampf((v - want - 1.0) * 0.4, 0, 0.8); if t.global_basis.y.y < lean: lean = t.global_basis.y.y; tip = g
			still = still + 1.0 / 120.0 if absf(v) < 0.5 else 0.0
			if still > 5.0 or t.global_basis.y.y < 0.3 or flat(p[i], g) > 25.0: help.append("%d, %d (%s)" % [g.x, g.z, "stuck" if still > 5.0 else "rolled" if t.global_basis.y.y < 0.3 else "off the road"]); i = mini(i + 3, p.size() - 2); var e := p[i + 1] - p[i]; t.place(p[i] + Vector3.UP * 1.2, atan2(-e.x, -e.z), Vector3.UP); still = 0.0
		ok("drive " + R[r].name, help.is_empty(), "%d m in %d s, most lean %d degrees at %d, %d  %s" % [roundi(p.size() * 6.0), secs_, rad_to_deg(acos(clampf(lean, -1, 1))), tip.x, tip.z, str(help)])
	print("ROADS DRIVE DONE %d bad" % bad); get_tree().quit()
func run(dir: String) -> void:
	ed = main.roads
	if ed == null: print("CHECK FAIL no editor"); print("ROADS TEST DONE 1 bad"); get_tree().quit(1); return
	if dir == "late": await late(); get_tree().quit(); return
	if dir == "drive": await drive(); return
	if dir == "main": await main_roads(); return
	if dir == "share": await sharing(); return
	if dir == "pen": await penned(); return
	if dir == "fly": await flown(); return
	if dir == "many": var t := FlyManyTest.new(); t.main = main; add_child(t); await t.many(); return
	if dir.begins_with("flypics"): await fly_pictures(dir.trim_prefix("flypics:")); return
	if dir == "sync": var t := TrailSyncTest.new(); t.main = main; add_child(t); await t.alone(); return
	await ed.open()
	if dir != "test": await pictures(dir); get_tree().quit(); return
	ed.plan.put("[[],[],[],[]]"); ed._back_to(ed.plan.state()); ed.undo_.clear()
	var P := ed.plan; ok("opens on the whole map from above", main.state == "roads" and at(-3000, -3000).x > 0 and at(3000, 3000).y < ed.sheet.size.y and at(0, -3000).y < at(0, 3000).y, "%s" % at(-3000, -3000)); ok("the pointer finds the ground", ed.ground(at(-470, 170)).distance_to(Vector3(-470, main.world.height(-470, 170), 170)) < 12.0)
	var h0 := hash(main.world.h); ed.tool = "edit"; await press("2   Highway"); ok("a tool button works", ed.tool == "highway")
	for p in [[-470, 170], [-300, 420], [-100, 700]]: await click(at(p[0], p[1]))
	ok("three clicks, three points", ed.cur != null and ed.cur.points.size() == 3); await press("Finish line"); ok("highway by clicking", P.lines.size() == 1 and P.lines[0].kind == "highway")
	await key(KEY_3); await drag(at(330, -560), at(900, -900), MOUSE_BUTTON_LEFT, 40.0); ok("dirt road in one stroke", P.lines.size() == 2 and P.lines[1].points.size() >= 3 and P.lines[1].points.size() < 40, "%d points" % P.lines[-1].points.size())
	await key(KEY_4)
	for p in [[-1700, -400], [-1500, -600], [-1300, -900]]: await click(at(p[0], p[1]))
	await key(KEY_ENTER); ok("trail, Enter ends it", P.lines.size() == 3)
	var c: Dictionary = main.world.info.climbs[0]; ed.focus = Vector3(c.foot[0], 0, c.foot[1]); ed.dist = 900.0; ed._place_camera(); await key(KEY_5); await click(at(c.foot[0], c.foot[1])); await click(at(c.top[0], c.top[1])); await key(KEY_ENTER); var deg := rad_to_deg(atan(ed._facts_of(P.lines[-1]).top)); ok("hill climb shows its angle", P.lines.size() == 4 and absf(deg - c.deg) < 3.0, "%.1f for %d" % [deg, c.deg])
	var f: Array = main.world.info.fords[main.world.info.fords.size() / 2].at; ed.focus = Vector3(f[0], 0, f[1]); ed._place_camera(); await key(KEY_6); await click(at(f[0], f[1])); ok("ford", P.crossings.size() == 1 and P.crossings[0].kind == "ford"); await press("Make it a bridge"); ok("ford to bridge", P.crossings[0].kind == "bridge")
	await key(KEY_HOME); await key(KEY_7); await click(at(-470, 170)); await press("Camp"); ed._asking.box.text = "Base camp"; await press("Put it here"); ok("place with a name", P.places.size() == 1 and P.places[0].type == "Camp" and P.places[0].name == "Base camp")
	await key(KEY_8); await click(at(700, -2400)); ed._asking.box.text = "Rock garden here"; await press("Put it here"); ok("note", P.notes.size() == 1)
	# changing things
	await key(KEY_1); await click(at(-200, 565)); ok("pick a road", is_same(ed.sel, P.lines[0])); var was := P.state(); var n: int = P.lines[0].points.size(); var q: Array = P.lines[0].points[1]; await drag(at(q[0], q[1]), at(q[0], q[1]) + Vector2(-25, 25)); ok("drag a point", P.state() != was and P.lines[0].points.size() == n); await key(KEY_Z, true); ok("undo", P.state() == was); await key(KEY_Y, true); ok("redo", P.state() != was); await key(KEY_Z, true)
	await click(at(-200, 565)); await click(at(-200, 565)); ok("a click on a picked road adds a point", P.lines[0].points.size() == n + 1, "%s" % [P.lines[0].points]); await press("Delete this point"); ok("delete a point", P.lines[0].points.size() == n)
	for b in ed._row.get_children(): if b is LineEdit: b.grab_focus(); b.text = "Main street"; b.release_focus()
	await frames(); ok("name a road", P.lines[0].name == "Main street"); await key(KEY_9); await click(at(-1500, -600)); ok("eraser", P.lines.size() == 3); await press("Undo"); ok("undo brings it back", P.lines.size() == 4)
	# looking around
	var g0 = ed.ground(Vector2(900, 400)); to(Vector2(900, 400)); for k in 6: button(Vector2(900, 400), MOUSE_BUTTON_WHEEL_UP, true); button(Vector2(900, 400), MOUSE_BUTTON_WHEEL_UP, false)
	var g1 = ed.ground(Vector2(900, 400)); ok("the wheel zooms to the pointer", ed.dist < RoadEditor.FULL * 0.6 and g0.distance_to(g1) < 40.0, "%.0f m off" % g0.distance_to(g1)); await drag(Vector2(900, 400), Vector2(1000, 300), MOUSE_BUTTON_RIGHT); ok("the right button turns", ed.yaw != 0.0 and ed.pitch < 85.0)
	var a = ed.ground(Vector2(800, 500)); await drag(Vector2(800, 500), Vector2(700, 450), MOUSE_BUTTON_MIDDLE); var b2 = ed.ground(Vector2(700, 450)); ok("the middle button moves the map", a != null and b2 != null and a.distance_to(b2) < 60.0, "%.0f m off" % (a.distance_to(b2) if a != null and b2 != null else -1.0)); ok("nothing was drawn by that", P.lines.size() == 4); await press("Top view"); ok("Top view", ed.pitch > 89.0 and ed.yaw == 0.0)
	for t in ["Height lines", "Steepness", "Easy ways", "Trees"]: await press(t)
	ok("switches", not ed.show_lines and ed.show_steep and ed.show_easy and ed.show_trees); for t in ["Height lines", "Steepness", "Easy ways", "Trees"]: await press(t)
	# driving and back
	var view := [ed.focus, ed.dist, ed.yaw, ed.pitch]; var spot: Vector2 = at(ed.focus.x, ed.focus.z); to(spot); var where = ed.ground(spot); await key(KEY_G); for k in 90: await get_tree().physics_frame
	ok("Drive here", main.state == "play" and not ed.on and RoadsTest.flat(main.truck.global_position, where) < 160.0, "%.0f m away, on the flattest spot near it" % RoadsTest.flat(main.truck.global_position, where)); await key(KEY_TAB); await frames(8); ok("Tab goes back to the same view", ed.on and main.state == "roads" and view == [ed.focus, ed.dist, ed.yaw, ed.pitch])
	# files
	ok("it keeps itself", FileAccess.file_exists(RoadEditor.AUTO) and FileAccess.get_file_as_string(RoadEditor.AUTO) == P.text()); await press("Save for Claude"); ok("Save for Claude", FileAccess.file_exists(ed.last_saved), ed.last_saved); var mine := P.state(); var other := RoadPlan.new(main.world); ok("the file opens again, exactly the same", other.take(FileAccess.get_file_as_string(ed.last_saved)) and _same(other.state(), mine), "" if _same(other.state(), mine) else other.state().left(400) + "\n" + mine.left(400))
	if arg("out") != "": DirAccess.copy_absolute(ed.last_saved, arg("out"))
	var junk := "user://junk.json"; for s in ["", "[]", '{"a":1}', '{"format":"hollow_ridge_roads","lines":[{"kind":"x"},{"kind":"dirt","points":[[1,2]]},5]}']: FileAccess.open(junk, FileAccess.WRITE).store_string(s); if s.length() < 20: ed.open_drawing(junk)
	ok("a wrong file does no harm", _same(P.state(), mine)); ed.open_drawing(junk); ok("half a file gives an empty drawing, and Undo brings ours back", P.lines.is_empty()); ed.undo(); ok("ours is back", _same(P.state(), mine))
	if arg("file") != "": var d = JSON.parse_string(FileAccess.get_file_as_string(arg("file"))); var good := ed.open_drawing(arg("file")); var steep := 0.0; for i in P.lines.size(): steep = maxf(steep, absf(ed._facts_of(P.lines[i]).top - d.lines[i].steepest)); ok("opens a drawing from the page", good and P.lines.size() == d.lines.size() and P.places.size() == d.places.size(), "%d roads, steepness differs by at most %.3f" % [P.lines.size(), steep]); ed.undo()
	ok("the ground was never touched", hash(main.world.h) == h0); ed.to_menu(); await frames(4); ok("Menu goes to the title", main.state == "title" and main.menu.is_open() and not ed.on)
	print("ROADS TEST DONE %d bad" % bad); get_tree().quit(1 if bad else 0)
static func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func _same(a: String, b: String) -> bool: return JSON.stringify(JSON.parse_string(a)) == JSON.stringify(JSON.parse_string(b))

## Flying and drawing: keys, mouse and controller. --bigroads=fly
func held(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func fly_for(k: Key, n: int) -> void: held(k, true); await frames(n); held(k, false); await frames(1)
func stick(a: JoyAxis, v: float) -> void: var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; Input.parse_input_event(e); Input.flush_buffered_events()
func pad(b: JoyButton, down := true) -> void: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; get_viewport().push_input(e, true)
## A place on the screen where the ground is, between so many metres away.
func bare(x: float, y: float) -> Vector2:
	var s: Vector2 = ed.sheet.size
	for k in 20: var p := Vector2(s.x * x, s.y * minf(y + k * 0.02, 0.9)); var g = ed.ground(p); if g != null and g.distance_to(ed.fly.eye) < 400.0: return p
	return Vector2(s.x * x, s.y * 0.85)
func flown() -> void:
	var f: RoadFly = ed.fly; await ed.open(); await frames(4); var P := ed.plan; P.put("[[],[],[],[]]"); ed._back_to(P.state()); ed.undo_.clear(); var c: Camera3D = main.cam; var t: Vector3 = main.truck.global_position
	ok("it opens flying, close to the truck", f.on and c.global_position.distance_to(t) < 60.0 and c.global_position.y > t.y + 8.0, "%.0f m" % c.global_position.distance_to(t)); ok("the truck is in the picture", Rect2(Vector2.ZERO, ed.sheet.size).has_point(c.unproject_position(t)) and not c.is_position_behind(t))
	ok("the world looks as it does while driving", main.sun.shadow_enabled and main.env.fog_enabled and ed.show_trees and not ed.show_lines and world_clear() == 0.0)
	var a := f.eye; var w := f.way(); await fly_for(KEY_W, 30); var d := f.eye - a; ok("W flies forward", d.length() > 5.0 and Vector2(d.x, d.z).normalized().dot(Vector2(w.x, w.z).normalized()) > 0.98, "%.1f m" % d.length())
	a = f.eye; await fly_for(KEY_SPACE, 30); ok("Space goes up", f.eye.y > a.y + 5.0); a = f.eye; await fly_for(KEY_D, 20); ok("D goes right", (f.eye - a).dot(c.global_basis.x) > 3.0)
	a = f.eye; await fly_for(KEY_W, 20); var slow := a.distance_to(f.eye); held(KEY_SHIFT, true); a = f.eye; await fly_for(KEY_W, 20); held(KEY_SHIFT, false); ok("Shift is fast", a.distance_to(f.eye) > slow * 2.5, "%.0f and %.0f m" % [slow, a.distance_to(f.eye)])
	var y0 := ed.yaw; var l0 := f.look; await drag(Vector2(900, 400), Vector2(1000, 430), MOUSE_BUTTON_RIGHT); ok("the right button looks around", absf(ed.yaw - y0) > 0.2 and f.look < l0 and not f.looking); ok("and nothing was drawn", P.lines.is_empty() and ed.cur == null)
	for k in 120: held(KEY_C, true); await frames(1)
	held(KEY_C, false); await frames(1); ok("C stops above the ground", f.eye.y > main.world.height(f.eye.x, f.eye.z) + 1.4 and f.eye.y < main.world.height(f.eye.x, f.eye.z) + 4.0)
	# into the wall of the world, and the sky
	f.go(Vector3(99999, 99999, 0)); ok("not out of the world", f.eye.x < main.world.half and f.eye.y <= RoadFly.TOP); f.look = 1.0; f.place(); var n0 := P.lines.size(); await key(KEY_4); await click(Vector2(900, 300)); ok("a click on the sky does nothing", P.lines.size() == n0 and ed.cur == null)
	# a trail: click, fly on, click
	f.look_from(Vector3(-470, main.world.height(-470, 230) + 25.0, 230), Vector3(-560, main.world.height(-560, 120), 120)); f.place(); await frames(2); var want := []
	for k in 4:
		var q := bare(0.45 + 0.06 * (k % 2), 0.4); want.append(ed.ground(q)); await click(q); await fly_for(KEY_W, 25)
	ok("points go where I click, while flying on", ed.cur != null and ed.cur.points.size() == 4 and range(4).all(func(i): return Vector2(ed.cur.points[i][0] - want[i].x, ed.cur.points[i][1] - want[i].z).length() < 0.6), str(ed.cur.points if ed.cur != null else "")); ok("it lies on the ground", lies()); await key(KEY_BACKSPACE); ok("Backspace takes one back", ed.cur.points.size() == 3); await key(KEY_ENTER); ok("Enter finishes it", P.lines.size() == 1 and P.lines[0].kind == "trail" and ed.sel != null)
	# in one go, and holding the button while flying
	await key(KEY_3); var s: Vector2 = ed.sheet.size; await drag(bare(0.4, 0.5), bare(0.65, 0.55), MOUSE_BUTTON_LEFT, 25.0); ok("hold and draw in one go", P.lines.size() == 2 and P.lines[1].kind == "dirt" and P.lines[1].points.size() > 2, "%d points" % (P.lines[1].points.size() if P.lines.size() > 1 else 0))
	f.look_from(Vector3(0, main.world.height(0, 500) + 30.0, 500), Vector3(0, main.world.height(0, 430), 430)); f.place(); var mid := bare(0.5, 0.55); to(mid); button(mid, MOUSE_BUTTON_LEFT, true); _held = 1; to(mid + Vector2(14, 0)); await fly_for(KEY_W, 90); _held = 0; button(mid + Vector2(14, 0), MOUSE_BUTTON_LEFT, false); await frames(1); ok("hold the button and fly: the line follows", P.lines.size() == 3 and ed._facts_of(P.lines[2]).long > 25.0, "%.0f m" % (ed._facts_of(P.lines[2]).long if P.lines.size() > 2 else 0.0))
	# move a point
	await key(KEY_1); var l: Dictionary = P.lines[2]; ed._choose(l); var e0: Array = l.points[-1].duplicate(); f.look_from(Vector3(e0[0], main.world.height(e0[0], e0[1]) + 30.0, e0[1] + 40.0), Vector3(e0[0], main.world.height(e0[0], e0[1]), e0[1])); f.place(); await frames(2); var p := at(e0[0], e0[1]); await drag(p, p + Vector2(90, 20)); ok("drag a point", l.points[-1] != e0 and Vector2(l.points[-1][0] - e0[0], l.points[-1][1] - e0[1]).length() > 3.0); await key(KEY_Z, true); ok("undo", P.lines[2].points[-1] == e0)
	# the wheel
	a = f.eye; mid = bare(0.5, 0.5); var g = ed.ground(mid); for q in [true, false]: button(mid, MOUSE_BUTTON_WHEEL_UP, q)
	ok("the wheel goes to the pointer", f.eye.distance_to(g) < a.distance_to(g) - 2.0); for q in [true, false]: button(mid, MOUSE_BUTTON_WHEEL_DOWN, q)
	# from above, and down again
	await key(KEY_F); ok("F: the map from above", not f.on and ed.pitch > 89.0 and ed.show_lines and not ed.show_trees and not main.sun.shadow_enabled); ed.whole(); await frames(2); var far := at(1500, 700); to(far); var there = ed.ground(far); await key(KEY_F); var mid_g = ed.ground(ed.sheet.size * 0.5); ok("F again flies down to the pointer", f.on and f.eye.distance_to(there) < 130.0 and mid_g != null and mid_g.distance_to(there) < 45.0, "%.0f m away" % f.eye.distance_to(there)); ok("with trees and light again", main.sun.shadow_enabled and ed.show_trees and not ed.show_lines)
	await press("Map from above"); ok("the button too", not f.on); await press("Fly"); ok("and back", f.on); await key(KEY_T); ok("T hides the trees", not ed.show_trees); await key(KEY_T)
	# the controller
	main.using_pad = true; a = f.eye; stick(JOY_AXIS_LEFT_Y, -1.0); await frames(20); stick(JOY_AXIS_LEFT_Y, 0.0); ok("the left stick flies", a.distance_to(f.eye) > 3.0); y0 = ed.yaw; stick(JOY_AXIS_RIGHT_X, 1.0); await frames(20); stick(JOY_AXIS_RIGHT_X, 0.0); ok("the right stick looks", ed.yaw < y0 - 0.1); a = f.eye; stick(JOY_AXIS_TRIGGER_RIGHT, 1.0); await frames(20); stick(JOY_AXIS_TRIGGER_RIGHT, 0.0); ok("the trigger goes up", f.eye.y > a.y + 2.0); f.look = -0.6; f.place(); await frames(2)
	n0 = P.lines.size(); while ed.tool != "trail": pad(JOY_BUTTON_RIGHT_SHOULDER); await frames(1)
	for k in 3: pad(JOY_BUTTON_A); pad(JOY_BUTTON_A, false); await frames(1); f.go(Vector3(f.way().x, 0, f.way().z).normalized() * 25.0); await frames(2)
	ok("A puts points down in the middle", ed.cur != null and ed.cur.points.size() == 3); pad(JOY_BUTTON_X); await frames(1); ok("X finishes", P.lines.size() == n0 + 1); pad(JOY_BUTTON_Y); await frames(1); ok("Y undoes", P.lines.size() == n0); main.using_pad = false
	# driving, and back to the same view
	var v := [f.eye, ed.yaw, f.look]; mid = bare(0.5, 0.6); to(mid); await key(KEY_G); for k in 60: await get_tree().physics_frame
	ok("Drive here", main.state == "play" and not ed.on and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED); ok("the world is as it was", main.sun.shadow_enabled and main.env.fog_enabled and main.world.fine == 1.0 and world_clear() == 0.0); await key(KEY_TAB); await frames(12); ok("Tab goes back to the same view", ed.on and v == [f.eye, ed.yaw, f.look])
	var T: Truck = main.truck; ok("the test truck is the K10 with everything on it", T.id == "ridgeback" and TruckLibrary.UPGRADES.keys().all(func(k): return T.level(k) == TruckLibrary.UPGRADES[k]), "%s %s" % [T.id, T.up]); main.store(); ok("and the save knows nothing of it", main.fresh().up.is_empty() and not FileAccess.file_exists(main.path(main.slot)))
	# all the main roads, and how long a frame takes
	P.take(FileAccess.get_file_as_string(main.world.folder + "/main_roads.json")); ed._back_to(P.state()); var t0 := Time.get_ticks_usec(); for k in 20: ed.move(ed.mouse)
	print("a move of the pointer %.2f ms" % ((Time.get_ticks_usec() - t0) / 20000.0)); ed.pick("trail"); t0 = Time.get_ticks_usec(); for k in 20: ed.move(ed.mouse)
	print("the same while drawing %.2f ms" % ((Time.get_ticks_usec() - t0) / 20000.0)); ed.to_menu(); ok("Menu", not ed.on and main.menu.is_open()); print("ROADS FLY DONE %d bad" % bad); get_tree().quit()
func world_clear() -> float: return main.world.mats[0].get_shader_parameter("clear")
## Every corner of the line that is being drawn is on the ground or just above it.
func lies() -> bool:
	var m: Mesh = ed._nodes[ed.cur.id][0].mesh
	for v in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: var h: float = main.world.height(v.x, v.z); if v.y < h - 1.5 or v.y > maxf(h, main.world.water_level(v)) + 2.0: print("off the ground ", v, " ", h); return false
	return true
func fly_pictures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); var f: RoadFly = ed.fly; f.on = true; await ed.open(); await frames(10)
	var go := func(p: Vector3, to_: Vector3): p.y = main.world.height(p.x, p.z) + p.y; to_.y = main.world.height(to_.x, to_.z); f.look_from(p, to_); f.place(); main.world.settle(p); main.world.follow(p, 9999); await frames(12)
	main.world.settle(f.eye); await frames(8); await _snap(dir + "/1_open.png"); await go.call(Vector3(-470, 22, 230), Vector3(-600, 0, 100)); ed.pick("trail")
	for k in 4: await click(bare(0.42 + 0.07 * (k % 2), 0.75 - 0.1 * k))
	to(bare(0.6, 0.38)); await _snap(dir + "/2_draw.png"); await key(KEY_ENTER); ed.pick("edit"); await _snap(dir + "/3_done.png")
	for q in [["4_canyon", Vector3(1500, 60, 520), Vector3(1500, 0, 300)], ["5_forest", Vector3(-1500, 30, -500), Vector3(-1600, 0, -640)], ["6_high", Vector3(-300, 350, 900), Vector3(-500, 0, 100)]]: await go.call(q[1], q[2]); to(Vector2(960, 560)); await _snap("%s/%s.png" % [dir, q[0]])
	ed.set_fly(false); await _snap(dir + "/7_above.png"); print("PICTURES DONE"); get_tree().quit()
## With a screen: does the graphics card still have to prepare something after the loading screen? --bigroads=late
func _files(d: String, into: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(d): return
	for f in DirAccess.get_files_at(d): into[d + "/" + f] = "%d" % FileAccess.get_file_as_bytes(d + "/" + f).hex_encode().hash()
	for q in DirAccess.get_directories_at(d): _files(d + "/" + q, into)
func late() -> void:
	var t0 := Time.get_ticks_msec()
	while main.warm != null and is_instance_valid(main.warm) and not main.warm.finished: await get_tree().process_frame
	print("loading screen %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0)); await ed.open(); await frames(4); var was := {}; _files("user://shader_cache", was); var bad_ := []
	var look := func(what: String):
		await frames(4); var now := {}; _files("user://shader_cache", now); var n := 0
		for f in now:
			if was.get(f, "") != now[f]: n += 1; was[f] = now[f]
		print(what, " ", n)
		if n > 0: bad_.append(what)
	ed.pick("dirt"); await click(at(-470, 170)); await click(at(-300, 420)); await key(KEY_ENTER); await look.call("draw"); ed.show_steep = true; ed.show_trees = true; ed.show_easy = true; ed._looks(); ed.focus = Vector3(-300, 95, 100); ed.dist = 500.0; ed.pitch = 35.0; ed._place_camera(); await frames(60); await look.call("near, trees, steepness"); await key(KEY_7); await click(at(-470, 170)); await press("Put it here"); await look.call("place"); ed.drive(Vector3(-300, 0, 300)); await frames(30); await look.call("drive"); main.truck.throttle = 1.0; await frames(60); await look.call("driving"); await key(KEY_TAB); await frames(8); await look.call("back"); ed.to_menu(); await look.call("menu")
	ok("nothing is prepared after the loading screen", bad_.is_empty(), str(bad_)); print("ROADS LATE DONE")
func pictures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	if arg("file") != "": ed.open_drawing(arg("file"))
	await _snap(dir + "/1_whole.png"); ed.show_steep = true; ed._looks(); await _snap(dir + "/2_steep.png"); ed.show_steep = false; ed.show_easy = true; ed._looks()
	ed.focus = Vector3(-900, 200, -300); ed.dist = 2300.0; ed.pitch = 48.0; ed.yaw = 0.4; ed._place_camera(); ed.pick("edit")
	if ed.plan.lines.size() > 4: ed._choose(ed.plan.lines[4])
	await _snap(dir + "/3_turned.png"); ed.show_easy = false; ed.focus = Vector3(-300, 95, 100); ed.dist = 650.0; ed.pitch = 35.0; ed._choose(ed.plan.lines[0] if ed.plan.lines.size() else null); ed._place_camera(); await _snap(dir + "/4_close.png")
	ed.show_trees = true; ed._looks(); ed.focus = Vector3(1500, 100, 300); ed.dist = 1500.0; ed.pitch = 40.0; ed.yaw = -0.5; ed._choose(null); ed._place_camera(); main.world.settle(main.cam.global_position); await _snap(dir + "/5_canyon_trees.png"); print("PICTURES DONE")
func _snap(f: String) -> void: ed.sheet.queue_redraw(); await frames(5); main.world.follow(main.cam.global_position, 9999); await frames(3); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(f); print("saved ", f)
