class_name TrailSyncTest
extends Node
## Drawing together. Without a network, a few drawings in one game: -- --bigroads=sync
## Two games, at normal speed, each with its own XDG_DATA_HOME: -- --trails2=host --port=N, wait for READY, then -- --trails2=127.0.0.1:N --port=N. --pics=FOLDER on the second one saves pictures.
## Three: the same with --trails3= , and the third with --me=Cat
var main
var ed: RoadEditor
var bad := 0
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func frames(k := 2) -> void: for i in k: await get_tree().process_frame
func secs(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
static func trail(id: String, x: float, z: float, nm := "") -> Dictionary: return {"id": id, "kind": "trail", "name": nm, "points": [[x, z], [x + 40.0, z + 10.5], [x + 80.0, z]]}

# ---------- without a network
## One PC: a drawing, its records, and what is on its way to it.
class Peer:
	var s := TrailSync.new()
	var id := 0
	var wires := {}             # from player -> messages, in order
	var plan: RoadPlan
	func _init(w: BigWorld, n: int, saved := "", recs := "", when := 1000.0) -> void:
		id = n; s.who = "%010x" % n; s.by = "P%d" % n; plan = RoadPlan.new(w)
		if saved != "": plan.take(saved)
		s.begin(plan, recs, when)
	func look() -> String:      # what is in it, whoever drew it, in any order
		var o := []
		for q in s.things(): o.append(q + " " + TrailSync.sum(q[0], s.things()[q]))
		o.sort(); return JSON.stringify(o)
	func owners() -> String:
		var o := []
		for q in s.things(): if not s.shared(q): o.append(q + " " + s.things()[q].get("who", s.who))
		o.sort(); return JSON.stringify(o)
var time := 1000000.0
var _rng := RandomNumberGenerator.new()
func wire(all: Array) -> void:
	for p: Peer in all:
		p.s.clock = func() -> float: return time
		p.s.tell = func(to: int, what: String, a: Array) -> void:
			for q: Peer in all: if q == all[0] if not p.s.hosting else q.id == to: q.wires.get_or_add(p.id, []).append([what, a])
## Hands out what is on its way: each sender's in order, but who comes first is chance.
func run(all: Array, turns := 200, some := false) -> void:
	for t in turns:
		for p: Peer in all: p.s.turn()
		var left := true
		while left:
			left = false
			for p: Peer in all:
				for from in p.wires:
					if p.wires[from].is_empty() or _rng.randf() < 0.5: left = left or not p.wires[from].is_empty(); continue
					var m: Array = p.wires[from].pop_front(); left = true
					match m[0]:
						"list": p.s.callv("on_list", [from] + m[1])
						"put": p.s.callv("on_put", [from] + m[1])
						"now_is": p.s.callv("on_set", m[1])
						"need": p.s.callv("on_need", m[1])
						"no": p.s.callv("on_no", m[1])
			if some and _rng.randf() < 0.3: break
		time += 0.1
		if not some and not all.any(func(p): return p.s.busy() or p.wires.values().any(func(w): return not w.is_empty())): return
func meet(all: Array) -> void:
	wire(all); all[0].s.start(true)
	for p in all.slice(1): all[0].s.joined(p.id); p.s.start(false)
	run(all)
func part_(all: Array) -> void: for p in all: p.s.stop(); p.wires.clear()
func same(all: Array) -> bool:
	for p: Peer in all:
		for q in [[p.look(), all[0].look()], [p.owners(), all[0].owners()]]:
			if q[0] == q[1]: continue
			var a: Array = JSON.parse_string(q[0]); var b: Array = JSON.parse_string(q[1]); print("  P%d and P%d differ: %s / %s" % [p.id, all[0].id, str(a.filter(func(v): return not v in b)).left(300), str(b.filter(func(v): return not v in a)).left(300)]); return false
	return true
func alone() -> void:
	ed = main.roads; await frames(3); var w: BigWorld = main.world; _rng.seed = 7; var base := FileAccess.get_file_as_string(w.folder + "/main_roads.json"); var A := Peer.new(w, 1, base); var B := Peer.new(w, 2, base); var C := Peer.new(w, 3, base); var n0 := A.plan.lines.size()
	wire([A, B, C]); A.plan.lines.append(trail("a1", 0, 0, "One")); A.plan.notes.append({"text": "deep mud", "x": 5.0, "z": 6.0}); A.s.mine(); B.plan.lines.append(trail("b1", 300, 0)); B.plan.crossings.append({"kind": "ford", "x": 50.0, "z": 60.0}); B.s.mine()
	meet([A, B]); ok("two drawings become one", same([A, B]) and A.plan.lines.size() == n0 + 2 and A.plan.notes.size() == 1 and A.plan.crossings.size() == 1, "%d lines" % A.plan.lines.size())
	ok("each knows whose it is", not A.s.find("l:a1").has("who") and B.s.find("l:a1").who == A.s.who and B.s.find("l:a1").by == "P1" and not B.s.find("l:b1").has("who") and A.s.find("l:b1").who == B.s.who)
	var before := A.look(); part_([A, B]); meet([A, B]); ok("meeting again changes nothing", A.look() == before and same([A, B]))
	# live
	B.s.find("l:a1").points[1] = [44.0, 55.0]; B.s.mine(); run([A, B]); ok("he can change ours, and it stays ours", A.s.find("l:a1").points[1][0] == 44.0 and not A.s.find("l:a1").has("who") and B.s.find("l:a1").who == A.s.who and same([A, B]))
	for k in 5: A.s.find("l:b1").points[0] = [float(k), 1.0]; A.s.mine(); B.s.find("l:b1").points[0] = [float(k), 2.0]; B.s.mine(); run([A, B], 2, true)
	run([A, B]); ok("both on one line at once: the same for both", same([A, B]), str(A.s.find("l:b1").points[0])); var b1 = A.s.find("l:b1"); A.plan.lines.erase(b1); A.s.mine(); B.s.find("l:b1").points[0] = [9.0, 9.0]; B.s.mine(); run([A, B]); ok("one takes it out while the other changes it: the last one counts", same([A, B]), "there" if A.s.find("l:b1") else "gone")
	# a third one, late, with something of his own
	C.plan.lines.append(trail("c1", 0, 500)); C.s.mine(); A.s.joined(3); wire([A, B, C]); C.s.start(false); run([A, B, C]); ok("who comes later gets all of it, and brings his", same([A, B, C]) and C.plan.lines.size() == A.plan.lines.size() and B.s.find("l:c1") != null and B.s.find("l:c1").who == C.s.who)
	for k in 400:      # everybody does everything at once
		var p: Peer = [A, B, C][_rng.randi() % 3]; var x := _rng.randf_range(-900, 900); var l: Array = p.plan.lines.slice(n0)
		match _rng.randi() % 6:
			0: p.plan.lines.append(trail("x%d" % k, x, x))
			1, 2: if l.size(): l[_rng.randi() % l.size()].points[1] = [x, x]
			3: if l.size() > 3: p.plan.lines.erase(l[_rng.randi() % l.size()])
			4: p.plan.notes.append({"text": "n%d" % k, "x": x, "z": x})
			5: if p.plan.notes.size() > 1: p.plan.notes.remove_at(_rng.randi() % p.plan.notes.size())
		p.s.mine(); run([A, B, C], 1, true)
	run([A, B, C]); var ids := {}
	for l in A.plan.lines: ids[l.id] = true
	ok("400 changes by three at once: all the same, nothing twice", same([A, B, C]) and ids.size() == A.plan.lines.size() and not A.s.busy() and not B.s.busy(), "%d trails, %d notes" % [A.plan.lines.size() - n0, A.plan.notes.size()])
	# apart, and back
	part_([A, B, C]); time += 100.0; A.plan.lines = A.plan.lines.slice(0, n0); B.plan.lines = B.plan.lines.slice(0, n0); C.plan.lines = C.plan.lines.slice(0, n0)
	for p in [A, B, C]: p.s.mine()
	A.plan.lines.append(trail("a5", 0, 0)); A.plan.lines.append(trail("a6", 0, 90)); A.plan.lines.append(trail("a7", 0, 180)); A.s.mine(); meet([A, B]); part_([A, B]); time += 100.0; A.s.find("l:a5").name = "older"; A.s.mine(); time += 50.0; B.s.find("l:a5").name = "newer"; B.plan.lines.erase(B.s.find("l:a6")); B.s.mine(); A.plan.lines.erase(A.s.find("l:a7")); A.s.mine()
	var a_text := A.plan.text(); var a_recs := A.s.text(); var A2 := Peer.new(w, 1, a_text, a_recs, time); time += 30.0; meet([A2, B]); ok("changed by both while apart: the last one counts", A2.s.find("l:a5").name == "newer" and same([A2, B])); ok("what he took out of his copy is still ours", B.s.find("l:a6") != null and A2.s.find("l:a6") != null); ok("what we took out ourselves goes from his copy", B.s.find("l:a7") == null and A2.s.find("l:a7") == null); part_([A2, B])
	A2.plan.lines.erase(A2.s.find("l:a5")); A2.s.mine(); time += 10.0; wire([B, A2]); meet([B, A2]); ok("the same when he hosts", B.s.find("l:a5") == null and same([A2, B])); part_([A2, B])
	var lost := Peer.new(w, 1, base, A2.s.text(), time); ok("there is something to lose", lost.s.find("l:a6") == null and B.s.find("l:a6") != null); meet([B, lost]); ok("a lost drawing comes back from a friend", lost.s.find("l:a6") != null and not lost.s.find("l:a6").has("who") and same([B, lost])); part_([B, lost])
	var m: Dictionary = B.plan.lines[3]; m.points[1][0] += 25.0; B.s.mine(); var gone_id: String = B.plan.lines[5].id; B.plan.lines.remove_at(5); B.s.mine(); meet([lost, B]); ok("main roads: one moved, one taken out", lost.s.find("l:" + m.id).points[1][0] == m.points[1][0] and lost.s.find("l:" + gone_id) == null and same([lost, B])); part_([lost, B])
	# drawings from before there were records, with trails sent as text
	var O := RoadPlan.new(w); O.take(base); O.lines.append(trail("o1", 0, 0)); O.lines.append(trail("o2", 0, 90)); O.notes.append({"text": "here", "x": 1.0, "z": 2.0}); var P := RoadPlan.new(w); P.take(base); SharePlan.add(P, SharePlan.unpack(SharePlan.pack(O, "0000000001", "P1")), "0000000002"); P.lines.append(trail("p1", 0, 300)); O.lines.remove_at(O.lines.size() - 1); O.lines[-1].name = "Named later"; var X := Peer.new(w, 1, O.text()); var Y := Peer.new(w, 2, P.text())
	meet([Y, X]); ok("old drawings: what each drew himself is right, and nothing doubles", same([X, Y]) and Y.s.find("l:o1").name == "Named later" and Y.s.find("l:o2") == null and X.s.find("l:p1") != null and X.plan.notes.size() == 1 and X.plan.lines.size() == n0 + 2, "%d lines, %d notes" % [X.plan.lines.size() - n0, X.plan.notes.size()]); part_([X, Y]); X = Peer.new(w, 1, O.text()); Y = Peer.new(w, 2, P.text()); meet([X, Y]); ok("and the other way round", same([X, Y]) and X.s.find("l:o1").name == "Named later" and X.s.find("l:o2") == null and Y.s.find("l:o2") == null and X.plan.notes.size() == 1)
	junk(X, Y, n0); await undoing(); print("ROADS SYNC DONE %d bad" % bad); get_tree().quit(int(bad > 0))
## What no game would send.
func junk(A: Peer, B: Peer, n0: int) -> void:
	var was := A.look(); var s: TrailSync = A.s; var sq := func(a) -> Array: return TrailSync.squeeze(JSON.stringify(a))
	var good := [["trail", "x", [0, 0, 100, 100]], B.s.who, "Ben"]
	var bads := [["l:z", [["trail", "x", [0, 0]], B.s.who, "b"]], ["l:z", [["rocket", "x", [0, 0, 9, 9]], B.s.who, "b"]], ["l:z", [["trail", "x", [0, 0, 9, "9"]], B.s.who, "b"]], ["l:z", [["trail", "x", [0, 0, 9]], B.s.who, "b"]], ["l:z", [["trail", 5, [0, 0, 9, 9]], B.s.who, "b"]], ["l:z", [["trail", "x", [0, 0, 9, 9]], "me", "b"]], ["l:z", {"a": 1}], ["l:z", []], ["n:z", [["t", 1], B.s.who, "b"]], ["n:z", [["t", "1", 2], B.s.who, "b"]], ["n:z", [["", 1, 2], B.s.who, "b"]], ["p:z", [["Town", "x", null, 2], B.s.who, "b"]], ["q:z", good], ["l:", good], ["l:" + "z".repeat(50), good], ["l:a\nb", good], ["zzz", good]]
	for q in bads: var z: Array = sq.call(q[1]); s.on_put(2, 1, q[0], 0.0, false, z[0], z[1]); if A.look() != was: ok("refuses " + str(q).left(60), false); was = A.look()
	var z2: Array = sq.call(good); s.on_put(2, 2, "l:z", 0.0, false, 50000000, z2[1]); s.on_put(2, 3, "l:z", 0.0, false, z2[0] + 5, z2[1]); s.on_put(2, 4, "l:z", 0.0, false, z2[0], PackedByteArray([1, 2, 3])); s.on_put(2, 5, "l:z", 0.0, false, -4, z2[1]); s.on_put(9, 5, "l:z", 0.0, false, z2[0], z2[1]); var many := []; many.resize(TrailSync.POINTS * 2 + 2); many.fill(1); var z3: Array = sq.call([["trail", "", many], B.s.who, "b"]); s.on_put(2, 6, "l:z", 0.0, false, z3[0], z3[1])
	var zig := []
	for k in 400: zig.append(60000 if k % 2 == 0 else -60000); zig.append(0)
	z3 = sq.call([["trail", "", zig], B.s.who, "b"]); s.on_put(2, 6, "l:z", 0.0, false, z3[0], z3[1]); s.on_list(2, "x", false, 0, 1, 5, z2[1]); s.on_list(2, B.s.who, false, 0, 99, 5, z2[1]); s.on_list(2, B.s.who, false, 3, 9, z2[0], z2[1]); s.on_need(["l:a"]); ok("nonsense changes nothing", A.look() == was)
	var far: Array = sq.call([["trail", "x".repeat(900), [0, 0, 1e300, -1e300, 5, 5]], B.s.who, "b".repeat(99)]); s.on_put(2, 7, "l:far", NAN, false, far[0], far[1]); var f = s.find("l:far"); ok("too far and too long is cut to fit", f == null or f.name.length() <= 200 and f.by.length() <= 24 and TrailSync.long(f) < TrailSync.LONG and f.points.all(func(p): return absf(p[0]) <= main.world.half and absf(p[1]) <= main.world.half), "refused" if f == null else str(f.points)); if f: A.plan.lines.erase(f)
	A.s.mine(); run([A, B]); part_([A, B]); var most: int = TrailSync.CAP.n; for k in most: A.plan.notes.append({"text": "k%d" % k, "x": k * 1.0, "z": 0.0})
	A.s.mine(); meet([A, B]); B.plan.notes.append({"text": "one too many", "x": 0.0, "z": 0.0}); B.s.mine(); run([A, B]); ok("a full drawing takes no more, and he keeps his", A.plan.notes.size() <= most + 1 and not A.plan.notes.any(func(n): return n.text == "one too many") and B.plan.notes.any(func(n): return n.text == "one too many") and B.s.full, "%d notes" % A.plan.notes.size())
	ok("everything goes in small pieces", n0 > 0 and TrailSync.squeeze("x".repeat(90000))[0] > TrailSync.RAW)
## Undo in the real editor, with a friend's changes in between.
func undoing() -> void:
	var P := ed.plan; P.take(FileAccess.get_file_as_string(main.world.folder + "/main_roads.json")); ed._back_to(P.state()); ed.undo_.clear(); ed.redo_.clear(); ed._theirs.clear(); var S := ed.live.sync; var far := "00000000bb"
	var his := func(o: Dictionary) -> void: o.who = far; o.by = "Ben"; S._apply("l:" + o.id, o, 0.0)
	var add := func(o: Dictionary) -> void: ed.push(); P.lines.append(o); ed._changed(o); ed.keep()
	var is_ := func(id: String): return SharePlan._find(P.lines, id)
	add.call(trail("u1", 0, 0)); his.call(trail("h1", 0, 200)); add.call(trail("u2", 0, 400)); his.call(trail("h1", 0, 222)); ed.undo(); ok("Undo takes ours back, not his", is_.call("u2") == null and is_.call("u1") != null and is_.call("h1").points[0][1] == 222.0); ed.undo(); ok("and the one before", is_.call("u1") == null and is_.call("h1") != null and is_.call("h1").points[0][1] == 222.0); his.call(trail("h2", 0, 600)); ed.redo(); ed.redo(); ok("Redo too", is_.call("u1") != null and is_.call("u2") != null and is_.call("h2") != null and is_.call("h1").points[0][1] == 222.0)
	ed.push(); is_.call("u1").name = "Ours"; ed.keep(); var o := trail("u1", 5, 5, "His"); S._apply("l:u1", o, 0.0); ed.undo(); ok("he changed ours after us: Undo leaves that", is_.call("u1").name == "His"); ed.push(); is_.call("h1").name = "Mine"; ed.keep(); ed.undo(); ok("our change to his goes back", is_.call("h1").name == "" and is_.call("h1").by == "Ben"); ed.gone(is_.call("h1")); S._apply("l:h2", null, 0.0); ed.undo(); ok("he takes one out: Undo does not bring it back", is_.call("h1") != null and is_.call("h2") == null)
	ed._choose(is_.call("u1")); ed.point = 2; S._apply("l:u1", {"id": "u1", "kind": "dirt", "name": "Short", "points": [[0.0, 0.0], [9.0, 9.0]]}, 0.0); ok("one we have picked stays picked while he changes it", is_same(ed.sel, is_.call("u1")) and ed.sel.name == "Short" and ed.point == -1); S._apply("l:u1", null, 0.0); ok("and is let go when he takes it out", ed.sel == null and not ed._nodes.has("u1"))
	ed.save(); var again := TrailSync.new(); again.who = S.who; var plan := RoadPlan.new(main.world); plan.take(FileAccess.get_file_as_string(RoadEditor.AUTO)); again.begin(plan, FileAccess.get_file_as_string(RoadEditor.LIVE), 5.0); ok("the records are there after a restart", again.scan().is_empty() and again.records.size() == S.records.size() and again.records["l:u1"][2], "%d" % again.records.size())
	for k in 120:
		var l := trail("s%d" % k, k * 10.0 - 600.0, 700.0)
		for q in 30: l.points.append([k * 10.0 - 600.0 + q, 720.0 + q * 25.0])
		P.lines.append(l)
	ed._all_lines(); ed.keep(); var t := Time.get_ticks_usec(); ed.keep(); var a := Time.get_ticks_usec(); S.scan(); print("  keeping 120 long trails: %.0f ms, %.0f of it to look for changes" % [(a - t) / 1000.0, (Time.get_ticks_usec() - a) / 1000.0]); await frames(2)

# ---------- two or three games
var net: Net
func soon(f: Callable, s := 30.0) -> bool:
	var stop := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < stop:
		if f.call(): return true
		await get_tree().process_frame
	return false
func step(n: int) -> void: net._test_step.rpc(n); await soon(func(): return net.test_step >= n, 90.0)
func phys(k: int) -> void: for q in k: await get_tree().physics_frame
## Pulls the truck along these places, as fast as a truck goes.
func ride(from: Vector2, way: Array, v := 8.0) -> void:
	var t: Truck = main.truck; var p := from; t.freeze = true
	for q: Vector2 in way:
		while p.distance_to(q) > 0.2: p = p.move_toward(q, v / 60.0); t.move_to = null; t.global_position = Vector3(p.x, main.world.height(p.x, p.y) + 1.0, p.y); await get_tree().physics_frame
	t.freeze = false; t.place(Vector3(p.x, main.world.height(p.x, p.y) + 1.1, p.y), 0.0)
func line(id: String): return SharePlan._find(ed.plan.lines, id)
func named(s: String):
	for l in ed.plan.lines:
		if l.name == s: return l
	return null
func draw(nm: String, a: Array) -> Dictionary: ed.push(); var l := {"id": RoadPlan.fresh_id(), "kind": "trail", "name": nm, "points": a}; ed.plan.lines.append(l); ed._changed(l); ed.keep(); return l
func digest() -> String:
	var o := []; var all := ed.live.sync.things()
	for k in all: o.append(k + TrailSync.sum(k[0], all[k]))
	o.sort(); return JSON.stringify(o).md5_text()
func snap(nm: String) -> void:
	var dir := TestDriver.option("pics")
	if dir == "": return
	DirAccess.make_dir_recursive_absolute(dir); await frames(20); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); print("shot ", nm)
## One hosts, two join, one of them late. All draw, a guest drives one in, and in the end all three have the same.
func trio() -> void:
	net = main.net; ed = main.roads; var how := TestDriver.option("trails3"); var host := how == "host"; var late := TestDriver.option("me") == "Cat"; var me := "Sam" if host else "Cat" if late else "Ben"; main.settings.name = me; main.jobs.quiet = true; await frames(4); main.menu._go(); main.bot.active = true; draw(me + " before", [[0.0, 90.0 * me.length()], [50.0, 7.0]])
	if host: ok("Sam hosts", net.host()); print("READY")
	else:
		if late: await secs(20.0)
		for k in 30:
			net.join(how); await soon(func(): return net.joining <= 0.0, 40.0)
			if net.on: break
			await secs(2.0)
	var me_ := func(nm: String, good: bool, note := "") -> void: ok(me + ": " + nm, good, note)
	if not late and not host:      # Ben draws and drives before Cat is there
		for k in 40: draw("early %d" % k, [[k * 20.0, 0.0], [k * 20.0, 90.0], [k * 20.0 + 9.0, 200.0]])
		main.look.jump(-300, 420); await phys(30); main.pen.start(); await ride(main.pen._at, [main.pen._at + Vector2(120, 0)])
	me_.call("three of us", await soon(func(): return net.players.size() == 3, 900.0)); main.bot.active = true
	if host or late: me_.call("sees Ben's trail, from its start", await soon(func(): return ed.growing.size() == 1 and ed.growing.values()[0].points.size() > 35, 30.0), "%d points" % (ed.growing.values()[0].points.size() if ed.growing.size() else 0)); me_.call("and all from before", await soon(func(): return named("early 39") != null and named("early 0") != null and named("Ben before") != null and named("Sam before") != null and named("Cat before") != null, 30.0))
	net.set_meta("n", 0); await secs(12.0)
	if not late and not host: main.pen.finish()
	var rng := RandomNumberGenerator.new(); rng.seed = me.hash()
	for k in 60:
		var l: Array = ed.plan.lines.filter(func(q): return not SharePlan.is_main(q) and q != main.pen.line); ed.push()
		match rng.randi() % 4:
			0: ed.plan.lines.append({"id": RoadPlan.fresh_id(), "kind": "trail", "name": "%s %d" % [me, k], "points": [[rng.randf_range(-900, 900), 0.0], [0.0, rng.randf_range(-900, 900)]]})
			1, 2: var q: Dictionary = l[rng.randi() % mini(6, l.size())]; q.points[0] = [rng.randf_range(-900, 900), 5.0]; ed._changed(q)
			3: ed.plan.lines.erase(l[rng.randi() % l.size()])
		ed.keep()
		if k % 9 == 8: ed.undo()
		await secs(0.12)
	await secs(3.0); await soon(func(): return not ed.live.sync.busy(), 30.0); await secs(4.0); var d := digest(); net.set_meta("spot", []); await secs(2.0); net._test_spot.rpc(Vector3(d.left(6).hex_to_int(), d.substr(6, 6).hex_to_int(), 0), Vector3.ZERO); await soon(func(): return net.get_meta("spot", []).size() > 0, 20.0); await secs(3.0); var got: Array = net.get_meta("spot", [])
	print(me, " has ", d, "  ", ed.plan.lines.size(), " lines"); me_.call("the same as a friend's after 180 changes by three", got.size() > 0 and got[0].x == d.left(6).hex_to_int() and got[0].y == d.substr(6, 6).hex_to_int()); me_.call("nothing was too much", ed.live.dropped == 0 and not ed.live.sync.full); await secs(5.0 if host else 1.0); print("TRAILS3 DONE %d bad" % bad); get_tree().quit(int(bad > 0))
func duo() -> void:
	if TestDriver.option("trails3") != "": await trio(); return
	net = main.net; ed = main.roads; var how := TestDriver.option("trails2"); var host := how == "host"; var me := "Sam" if host else TestDriver.option("me") if TestDriver.option("me") != "" else "Ben"; main.settings.name = me; main.jobs.quiet = true; var says := func(nm: String, good: bool, note := "") -> void: ok(me + ": " + nm, good, note)
	await frames(4); draw(me + " before", [[0.0 if host else 500.0, 0.0], [60.0 if host else 560.0, 30.0]]); main.menu._go(); main.bot.active = true
	if host:
		says.call("starts", net.host()); print("READY"); says.call("a friend is there", await soon(func(): return net.players.size() == 2, 900.0))
	else:
		var v: String = net.version(); ProjectSettings.set_setting("application/config/version", "0.1"); net.join(how); await soon(func(): return net.joining <= 0.0, 40.0); says.call("an older version is turned away with a reason", not net.on and "version 0.1" in net.note, net.note); says.call("and his drawing is as it was", named("Sam before") == null and named("Ben before") != null); ProjectSettings.set_setting("application/config/version", v); await secs(1.5); net.join(how); says.call("gets in", await soon(func(): return net.on, 60.0), net.note)
	if not net.on: get_tree().quit(1); return
	main.bot.active = true; var other := "Ben" if host else "Sam"; says.call("what was there before comes across", await soon(func(): return named(other + " before") != null, 30.0)); says.call("with his name", named(other + " before") != null and named(other + " before").get("by", "") == other); await step(1)
	# Sam drives one in, Ben watches from his truck
	var pen: TrailPen = main.pen; var S := Vector2(-300, 420); var way := [S + Vector2(60, 0), S + Vector2(100, 50), S + Vector2(100, 110)]
	if host:
		main.look.jump(S.x, S.y); await phys(60); S = Vector2(main.truck.global_position.x, main.truck.global_position.z); way = [S + Vector2(60, 0), S + Vector2(100, 50), S + Vector2(100, 110)]; pen.start(); var id: String = pen.line.id; await ride(S, way); await secs(1.0); await step(2); await step(3); pen.back_up(); await secs(1.0); await step(4); await step(5); pen.wish("Deep mud here"); pen.finish(); says.call("finished", line(id) != null and not pen.on()); await step(6)
	else:
		says.call("sees it grow while he drives", await soon(func(): return ed.growing.size() == 1 and ed.growing.values()[0].points.size() > 5, 60.0)); var l: Dictionary = ed.growing.values()[0] if ed.growing.size() else {"id": "", "points": []}; var n: int = l.points.size(); await step(2); var g: Truck = net.ghosts[1]; var e := Vector2(l.points[-1][0], l.points[-1][1]); says.call("right behind his truck", l.points.size() > n and e.distance_to(Vector2(g.global_position.x, g.global_position.z)) < 6.0, "%d points, then %d, %.1f m behind" % [n, l.points.size(), e.distance_to(Vector2(g.global_position.x, g.global_position.z))])
		if TestDriver.option("pics") != "": var gp: Vector3 = g.global_position; main.look.jump(gp.x + 20.0, gp.z - 60.0); await phys(30); main.set_process(false); main.cam.global_position = gp + Vector3(14, 11, 16); main.cam.look_at(gp + Vector3(-6, 0, -30)); await snap("1_behind_his_truck"); main.set_process(true)
		says.call("drawn on the ground, not in the drawing yet", ed._nodes.has(l.id) and ed._nodes[l.id][0].mesh != null and ed._nodes[l.id][0].visible and line(l.id) == null); n = l.points.size(); await step(3); await step(4); says.call("going back rubs it out here too", ed.growing.values()[0].points.size() < n - 4, "%d of %d points" % [ed.growing.values()[0].points.size(), n]); await step(5); says.call("the finished one takes its place", await soon(func(): return line(l.id) != null and ed.growing.is_empty(), 15.0)); says.call("with the note", await soon(func(): return ed.plan.notes.size() == 1 and ed.plan.notes[0].text == "Deep mud here", 10.0)); await step(6)
	# Ben on the drawing screen, Sam in his truck
	if not host:
		says.call("the drawing screen can be opened", ed.can_open()); await ed.open(); says.call("and is open while we play", ed.on and net.on and not get_tree().paused); draw("Drawn from above", [[-900.0, -300.0], [-850.0, -250.0], [-800.0, -300.0]]); ed.push(); ed.plan.crossings.append({"kind": "ford", "x": -850.0, "z": -260.0}); ed.plan.places.append({"type": "Camp", "name": "Ben's camp", "x": -900.0, "z": -300.0}); ed.keep(); await step(7)
	else: says.call("sees what is drawn from above", await soon(func(): return named("Drawn from above") != null, 60.0)); says.call("the crossing and the place too", await soon(func(): return ed.plan.crossings.size() == 1 and ed.plan.places.any(func(p): return p.name == "Ben's camp"), 10.0)); await step(7)
	# both on the same line, again and again
	var c = named("Drawn from above")
	for k in 12: ed.push(); c.points[1] = [-850.0 - k * (2.0 if host else 3.0), -250.0]; ed._changed(c); ed.keep(); await secs(0.13 if host else 0.17)
	await soon(func(): return not ed.live.sync.busy(), 20.0); await secs(1.0); await step(8)
	# Undo is for our own
	if host: draw("Sam's second", [[100.0, 0.0], [160.0, 30.0]]); await step(9); await step(10); ed.undo(); await step(11); says.call("Undo took ours, his is still here", named("Sam's second") == null and named("Ben's second") != null)
	else: await step(9); await soon(func(): return named("Sam's second") != null, 15.0); draw("Ben's second", [[600.0, 0.0], [660.0, 30.0]]); await secs(1.5); await step(10); await step(11); says.call("his Undo takes his out here", await soon(func(): return named("Sam's second") == null, 15.0) and named("Ben's second") != null)
	# one thrown away, and one taken out
	if host: pen.start(); await ride(pen._at, [pen._at + Vector2(0, 60)]); await secs(1.0); await step(12); pen.throw(); await secs(1.0); await step(13); ed.gone(named("Ben before")); await secs(1.0); await step(14)
	else: await soon(func(): return ed.growing.size() == 1 and ed.growing.values()[0].points.size() > 19, 30.0); await secs(0.5); var w: Dictionary = ed.growing.values()[0] if ed.growing.size() else {"id": "", "points": []}; var nd: Array = ed._nodes.get(w.id, []); says.call("seen on the drawing screen as well", w.points.size() > 15 and nd.size() == 2 and nd[0].visible and nd[0].mesh != null, "%d points, %s, %s to %s, truck %s" % [w.points.size(), str(nd.map(func(q): return [q.visible, q.mesh != null])), w.points.slice(0, 2), w.points.slice(-1), net.ghosts[1].global_position]); ed.focus = Vector3(-230, 100, 470); ed.dist = 420.0; ed.pitch = 60.0; ed._place_camera(); await snap("2_from_above"); ed._choose(ed.plan.lines.filter(func(l): return l.get("by", "") == "Sam" and l.name == "")[0]); await snap("3_picked"); ed._choose(null); await step(12); await step(13); says.call("a trail thrown away goes", await soon(func(): return ed.growing.is_empty(), 10.0)); await step(14); says.call("he takes out one of ours", await soon(func(): return named("Ben before") == null, 10.0))
	await soon(func(): return not ed.live.sync.busy(), 20.0); await secs(1.0); net.set_meta("spot", []); await step(15); var d := digest(); var v3 := Vector3(d.left(6).hex_to_int(), d.substr(6, 6).hex_to_int(), 0); net._test_spot.rpc(v3, Vector3.ZERO); await soon(func(): return net.get_meta("spot", []).size() > 0, 15.0); var got: Array = net.get_meta("spot", []); says.call("both drawings are the same", got.size() > 0 and got[0] == v3, "%d lines" % ed.plan.lines.size())
	says.call("sends little", ed.live.sent < 60000 and ed.live.biggest < 1500 and ed.live.dropped == 0, "%d bytes in all, biggest %d" % [ed.live.sent, ed.live.biggest]); await step(16)
	var n_ := ed.plan.lines.size()
	if not host: ed.to_menu(); says.call("Menu goes back to the truck, still together", main.state == "play" and net.on and main.menu.page == "pause"); await snap("4_pause"); main.menu.back(); await secs(1.0)
	if not host:
		net.leave(); await frames(3); var kept := RoadPlan.new(main.world); kept.take(FileAccess.get_file_as_string(RoadEditor.AUTO)); says.call("all of it is in his own file", kept.lines.size() == n_ and SharePlan._find(kept.lines, line(c.id).id) != null and kept.notes.size() == 1); ed.push(); line(c.id).name = "Named while away"; ed.keep(); await secs(1.0); net.join(how); await soon(func(): return net.on, 30.0); says.call("he comes back and nothing doubles", await soon(func(): return net.on and named("While he was away") != null, 20.0) and ed.plan.lines.size() == n_ + 1, "%d lines" % ed.plan.lines.size()); await secs(2.0); net.leave()
	else:
		await soon(func(): return net.players.size() == 1, 30.0); draw("While he was away", [[200.0, 0.0], [260.0, 30.0]]); says.call("he brings what he did alone", await soon(func(): return named("Named while away") != null, 60.0) and ed.plan.lines.size() == n_ + 1, "%d lines" % ed.plan.lines.size()); await soon(func(): return net.players.size() == 1, 30.0); await secs(1.0)
	print("TRAILS2 DONE %d bad" % bad); get_tree().quit(int(bad > 0))
