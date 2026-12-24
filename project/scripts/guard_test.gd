class_name GuardTest
extends Node
## What other people's games and files may do to us. Alone: -- --guard   With two players: -- --guard=host and -- --guard=ADDRESS (each tries nasty messages on the other; there must be no SCRIPT ERROR)
## Both players from one start, for any test with two: -- --guard=pair --a=--guard=host --b=--guard=127.0.0.1
var main
var bot: TestDriver
var bad := 0
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func run(how: String) -> void:
	if how == "pair": pair(); return
	await wait(0.5); main.jobs.quiet = true
	if how == "1": zips(); models(); trails(); saves(); messages()
	else: await duo(how)
	print("GUARD DONE %d bad" % bad); get_tree().quit(int(bad > 0))

func pair() -> void:
	var ids := []
	for k in ["a", "b"]:
		for x in OS.get_cmdline_user_args():
			if x.begins_with("--%s=" % k): ids.append(OS.create_process("env", ["XDG_DATA_HOME=" + ProjectSettings.globalize_path("user://pair_" + k), OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://"), "--"] + Array(x.trim_prefix("--%s=" % k).split(" "))))
	while ids.any(func(i): return OS.is_process_running(i)): OS.delay_msec(300)      # this one only waits
	print("PAIR DONE"); get_tree().quit()

# ---------- files
static func head(sig: int, a: Array) -> PackedByteArray:      # numbers of 2 or 4 bytes: [size, value]
	var b := PackedByteArray(); b.resize(4); b.encode_u32(0, sig)
	for x in a:
		var n := b.size(); b.resize(n + x[0])
		if x[0] == 2: b.encode_u16(n, x[1])
		else: b.encode_u32(n, x[1])
	return b
static func crc(b: PackedByteArray) -> int:
	var c := 0xffffffff
	for x in b:
		c ^= x
		for k in 8: c = c >> 1 ^ (0xedb88320 if c & 1 else 0)
	return c ^ 0xffffffff
static func stored(nm: String, d: PackedByteArray, says: int, at: int) -> Array:      # [the file, its line in the list]
	var n := nm.to_utf8_buffer(); var c := crc(d); var a := head(0x04034b50, [[2, 20], [2, 0], [2, 0], [4, 0], [4, c], [4, d.size()], [4, d.size()], [2, n.size()], [2, 0]]); a.append_array(n); a.append_array(d)
	var l := head(0x02014b50, [[2, 20], [2, 20], [2, 0], [2, 0], [4, 0], [4, c], [4, d.size()], [4, says], [2, n.size()], [2, 0], [2, 0], [2, 0], [2, 0], [4, 0], [4, at]]); l.append_array(n); return [a, l]
## A .zip with two lists: ours reads the first one, which lies about the size, and the unpacker the second one.
static func two_lists(nm: String, d: PackedByteArray) -> PackedByteArray:
	var real := stored(nm, d, d.size(), 0); var lie := stored(nm, d, 20, 0); var pad: int = lie[1].size(); var b := PackedByteArray(); b.resize(pad); b.append_array(real[0]); var at := b.size(); b.append_array(lie[1]); b.append_array(real[1])
	b.append_array(head(0x06054b50, [[2, 0], [2, 0], [2, 1], [2, 1], [4, pad], [4, at], [2, 0]])); return b
static func put(file: String, b: PackedByteArray) -> void: DirAccess.make_dir_recursive_absolute(file.get_base_dir()); var f := FileAccess.open(file, FileAccess.WRITE); f.store_buffer(b); f.close()
func zips() -> void:
	var big := PackedByteArray(); big.resize(9000); big.fill(32); var f := "user://guard/two.zip"
	put(f, two_lists("a/pack.json", big)); var z := ZIPReader.new(); z.open(f); ok("the trick .zip fools the unpacker", z.read_file("a/pack.json").size() == 9000); z.close()
	var l := MapPacks.zip_list(f); ok("a map pack .zip with two lists is refused", l.wrong != "", l.wrong); put(f, two_lists("truck.json", big)); ok("a truck .zip with two lists is refused", VehicleFiles.zip_list(f).is_empty())
	var p := MapPacks.fresh("Guard"); p.id = "guard_pack"; MapPacks.write(p); var got := MapPacks.export_zip(p.id); var b := FileAccess.get_file_as_bytes(got[0]); ok("an honest map pack .zip is still taken", MapPacks.import(got[0]).wrong == "" and got[1] == "")
	b.append_array(head(0x07064b50, [[4, 0], [4, 0], [4, 0], [4, 1]])); b.encode_u16(b.size() - 22, 20); put(f, b); ok("one with an end mark for giant files is refused", MapPacks.zip_list(f).wrong != "")
	b = FileAccess.get_file_as_bytes(got[0]); b.encode_u16(b.size() - 2, 5); b.append_array("hello".to_utf8_buffer()); put(f, b); ok("one with a remark at the end is still taken", MapPacks.zip_list(f).wrong == "", MapPacks.zip_list(f).wrong); MapPacks.erase(p.id)
## A model folder whose .import file points at a scene with a script in it.
func models() -> void:
	put("user://guard/m/evil.gd", "extends Node3D\nfunc _init() -> void: Engine.set_meta(\"guard_ran\", true)\n".to_utf8_buffer())
	put("user://guard/m/evil.tscn", "[gd_scene format=3]\n[ext_resource type=\"Script\" path=\"user://guard/m/evil.gd\" id=\"1\"]\n[node name=\"E\" type=\"Node3D\"]\nscript = ExtResource(\"1\")\n".to_utf8_buffer())
	put("user://guard/m/model.glb", "not a model".to_utf8_buffer()); put("user://guard/m/model.glb.import", "[remap]\n\nimporter=\"scene\"\ntype=\"PackedScene\"\npath=\"user://guard/m/evil.tscn\"\n".to_utf8_buffer())
	ok("such a folder could open a scene", ResourceLoader.exists("user://guard/m/model.glb", "PackedScene")); var n := TruckLibrary.open_model("user://guard/m/model.glb"); ok("but the game does not run it", n == null and not Engine.has_meta("guard_ran")); if n: n.free()
	ok("our own models still open", Truck.TRUCKS.values().filter(func(t): return str(t.get("model", "")).begins_with("res://")).all(func(t): var m := TruckLibrary.open_model(t.model); var there := m != null; if m: m.free(); return there))

# ---------- trail messages
static func message(o: Dictionary) -> String:
	var raw := JSON.stringify(o, "", false).to_utf8_buffer(); return "HRT1:%d:%s:%s:END" % [raw.size(), SharePlan._sum(raw), Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)).replace("+", "-").replace("/", "_").replace("=", "")]
func trails() -> void:
	var w := BigWorld.new(); w.load_map(BigWorld.MAP); var line := func(id: String, d: Array) -> Array: return [id, 2, "T", "bbbbbbbbbb", "Ben", d]
	var o := {"v": 1, "map": "bigcountry", "who": "bbbbbbbbbb", "by": "Ben", "lines": [line.call("t1", [0, 0, 500, 500])]}
	ok("a small message opens", not SharePlan.unpack(message(o)).is_empty()); var P := RoadPlan.new(w); ok("and comes in", SharePlan.add(P, SharePlan.unpack(message(o)), "aaaaaaaaaa").new == 1)
	var zig := []; for k in 30000: zig.append_array([60000 if k % 2 else -60000, 0])
	var c := message(o.merged({"lines": [line.call("t2", zig)]}, true)); var t := Time.get_ticks_msec(); ok("one that crosses the map 30000 times is refused", SharePlan.unpack(c).is_empty(), "%d letters, %d ms" % [c.length(), Time.get_ticks_msec() - t])
	var many := []; for k in 2500: many.append(line.call("m%d" % k, [0, 0, 9, 9]))
	ok("so is one with 2500 lines", SharePlan.unpack(message(o.merged({"lines": many}, true))).is_empty()); var marks := []; for k in 1500: marks.append({"x": k, "z": 0, "text": "n"})
	ok("and one with 1500 notes", SharePlan.unpack(message(o.merged({"notes": marks}, true))).is_empty())
	many = []
	for k in 300:
		var d := [k * 50, 0]
		for q in 60: d.append_array([80, 90 if q % 2 else -70])
		many.append(line.call("b%d" % k, d))
	t = Time.get_ticks_msec(); var r := SharePlan.unpack(message(o.merged({"lines": many}, true))); ok("300 long trails are fine", not r.is_empty() and SharePlan.add(RoadPlan.new(w), r, "aaaaaaaaaa").new == 300, "%d ms" % (Time.get_ticks_msec() - t))
	ok("a drawing that cannot be read takes nothing away", SharePlan.add(P, {"map": "bigcountry", "who": "bbbbbbbbbb", "by": "", "drawing": "{"}, "aaaaaaaaaa").gone == 0 and P.lines.size() == 1); w.free()

# ---------- saves
func saves() -> void:
	var f: String = main.path(main.slot); put(f, "{\"money\": 900, \"truck\": 5, \"hour\": \"late\", \"trails\": 3, \"damage\": null, \"kits\": 2}".to_utf8_buffer()); main._load()
	ok("a save with the wrong kinds of things in it opens", int(main.save.money) == 900 and int(main.save.kits) == 2 and main.save.trails is Dictionary and main.save.hour == 9.0 and main.save.damage == 0.0); var s: Dictionary = main.peek(main.slot); ok("and shows in the list", s.trails.size() == 0 and int(s.money) == 900)
	DirAccess.remove_absolute(f + main.SPARE); put(f, "{\"money\": 90".to_utf8_buffer()); main._load(); ok("a save that is cut off is kept beside", FileAccess.get_file_as_string(f + ".damaged") == "{\"money\": 90" and int(main.save.money) == int(Pay.D.start))
	main.save.money = 777; bot.active = false; main.store(); ok("saving leaves one whole file", int(main.peek(main.slot).money) == 777 and not FileAccess.file_exists(f + ".new")); DirAccess.remove_absolute(f); DirAccess.remove_absolute(f + ".damaged")
	if not main.used(4) and not main.used(5):
		put(main.path(4) + ".new", "{\"money\": 55}".to_utf8_buffer()); put(main.path(5) + ".new", "{\"mon".to_utf8_buffer()); main._rescue(); ok("a save that was just being put in place is found again", main.used(4) and int(main.peek(4).money) == 55 and not main.used(5))
		main.delete_slot(4); main.delete_slot(5); main._rescue(); ok("deleted stays deleted", not main.used(4) and not main.used(5))

# ---------- messages, looked at alone
const JUNK := [null, 5, -3, 1.5, NAN, "x", [], [1], {}, {"a": 1}, true]
func messages() -> void:
	var n: Net = main.net; var good := n._empty(); good.state = "go"; good.who = [1, 2]; good.trail = 1; good.gate = 2; good.got = {"a": 1}; ok("a real run is taken", n.good_run(good) and n.good_run(n._empty())); var end := good.duplicate(); end.state = ""; end.done = true; end.gate = main.gates_of(1).size(); ok("also at its end", n.good_run(end))
	var let := []
	for q in [["trail", 99], ["trail", -1], ["gate", 99], ["who", ["x"]], ["who", range(50)], ["state", "fly"], ["got", {"a": "x"}], ["twist", 4], ["done", null]]: var x := good.duplicate(); x[q[0]] = q[1]; if n.good_run(x): let.append(q)
	ok("broken ones are not", let.is_empty() and not n.good_run({}), str(let)); var fine := true
	for k in ["name", "truck", "up", "paint", "tag", "card"]:
		for j in JUNK + [{"engine": [], "tires": "x", "lift": 99}]: var c := Net.clean({k: j}); fine = fine and c.size() == 6 and Truck.TRUCKS.has(c.truck) and c.name.length() in range(1, 17) and c.up.values().all(func(v): return v >= 0 and v <= 3)
	ok("any player card is cleaned", fine); ok("a name cannot turn the text around", Net.clean({"name": "a\u202eb\r\nc"}).name == "a b  c", Net.clean({"name": "a\u202eb\r\nc"}).name)
	var J: Jobs = main.jobs; var had: int = main.save.money; J._receipt({"id": 5, "par": 5.0, "stars": 2, "grade": -9, "of": 0, "helps": 0, "trail": -1, "type": "supply", "kind": "", "dest": "x", "got": {}, "assist": false, "who": [J.me()], "conds": []}); var r: Dictionary = J._pay_soon[-1]; ok("a receipt with an odd grade is made ordinary", r.grade == 0); J._pay_soon.clear(); main.save.money = had
	J._receipt({"id": 6, "par": 5.0, "stars": 2, "grade": 1, "of": 3, "helps": 0, "trail": 1, "type": "trail", "kind": "", "dest": "x", "got": {J.me(): []}, "assist": false, "who": [], "conds": []}); ok("one with a list for a number is dropped", J._pay_soon.is_empty())

# ---------- two real games, each nasty to the other
func duo(how: String) -> void:
	var host := how == "host"; var n: Net = main.net; main.settings.name = "Sam" if host else "Ben"; var t: Truck = main.truck; var nan_free := func() -> bool: return t.global_transform.is_finite() and main.cam.global_transform.is_finite() and n.ghosts.values().all(func(g): return g.global_transform.is_finite())
	if host: main.menu._host(); print("READY")
	else: main.menu._go(); n.join(how)
	ok("%s: together" % main.settings.name, await bot.until(func(): return n.on and n.ghosts.size() == 1 and n.ghosts.values()[0].visible, 90.0)); await wait(1.0); var it: int = n.ghosts.keys()[0]
	var fl := PackedFloat32Array(); fl.resize(35); fl.fill(0.0); var far := fl.duplicate(); far.fill(3e38); far[6] = 1.0; var rig := PackedFloat32Array(); rig.resize(18); rig.fill(3e38)
	for k in 3:
		var ms := Time.get_ticks_msec() + 5000 + k; n._state.rpc(ms, fl, 0, 0); n._state.rpc(ms + 10, far, 31, 7777); n._state.rpc(ms, PackedFloat32Array([1]), 0, 0); n.haul._move.rpc(ms, rig, 1); await wait(0.1)
	for j in JUNK:
		n.haul._rig.rpc({"own": j, "truck": j}); n.haul._ask.rpc(str(j), 3)
		if host: n._players.rpc({1: j}); n._players.rpc({"x": {}}); n._run.rpc({"state": "go", "who": j}); n.jobs._receipt.rpc({"got": j}); n.jobs._board.rpc([j, {"type": "twist", "data": j}]); n._clock.rpc(NAN, true)
		else: n._hello.rpc_id(1, n.version(), {"name": j, "up": j, "paint": j, "truck": j, "card": j, "packs": MapPacks.list_hash()}); n._want.rpc_id(1, 99, false); n._here.rpc_id(1, -5); n.jobs._act.rpc_id(1, 1, "watch", [j]); n.ruts._want.rpc_id(1, NAN, 0.0)
		await wait(0.05)
	if host:      # a run on a trail that is not there, a job on one, and a player who is in no list
		var r := n._empty(); r.state = "go"; r.trail = 60; r.who = [it]; n._run.rpc(r); n.jobs._board.rpc([{"id": 9, "type": "twist", "kind": "night", "at": [0, 0, 0], "to": [0, 0, 0], "from": "", "dest": "", "par": 1.0, "stars": 1, "seed": 1, "step": 0, "helps": 0, "data": {"trail": 60}}])
	await wait(3.0); ok("%s: still on, and every place is a number" % main.settings.name, n.on and n.ghosts.size() == 1 and nan_free.call()); ok("%s: the clock and the run are sound" % main.settings.name, is_finite(main.hour) and n.good_run(n.run) and n.line(-1) is String and main.jobs.board.all(func(j): return j.type != "twist" or j.data.trail < 60))
	if not host: n._say_hello()
	await wait(2.0); ok("%s: and it still works" % main.settings.name, await bot.until(func(): return n.ghosts.values()[0].visible and n.fresh(it) and n.players[it].name in ["Sam", "Ben"], 15.0), str(n.players.get(it, {}).get("name"))); await wait(3.0 if host else 1.0); n.leave()
