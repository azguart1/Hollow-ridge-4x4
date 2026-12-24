class_name TunnelTest
extends Node
## Joining through a tunnel that loses big datagrams. test_driver.gd starts these: -- --tunnel=host and -- --tunnel=ADDRESS (two players), through tools/tunnel_proxy.py.
## The host has everything out that a joiner must be sent: a full list of objectives, moved logs, a trailer, a parked truck and old receipts.
var main
var bot: TestDriver
var who := ""
func ok(nm: String, good: bool, note := "") -> void: print("%s: CHECK %s %s  %s" % [who, "ok  " if good else "FAIL", nm, note])
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func size_of(nm: String, x) -> void: print("%s: SIZE %-28s %d" % [who, nm, var_to_bytes(x).size()])
## The same on both sides if everything arrived whole.
func sum() -> String:
	var j: Array = main.jobs.board.map(func(x): return [x.id, x.type, x.kind]); var l: Dictionary = main.obstacles.logs; var ids := l.keys(); ids.sort()
	return "%d objectives %d, %d logs %d" % [j.size(), hash(j), ids.size(), hash(ids.map(func(k): return [k, l[k].type]))]
## Without anybody else: -- --tunnel=self
func alone() -> void:
	who = "Self"; var net: Net = main.net; var bad := []; var d := Net.PORT
	for x in [["name.ply.gg:12345", ["name.ply.gg", 12345]], ["  udp://name.ply.gg:12345/ ", ["name.ply.gg", 12345]], ["\"a-b.tun.ply.gg:18778\"", ["a-b.tun.ply.gg", 18778]], ["a.tun.ply.gg : 18778", ["a.tun.ply.gg", 18778]], ["udp a.tun.ply.gg:18778.", ["a.tun.ply.gg", 18778]], ["\u200ba.ply.gg:1\n", ["a.ply.gg", 1]], ["a.tun.ply.gg", ["a.tun.ply.gg", -1]], ["1.2.3.4:18778", ["1.2.3.4", 18778]], ["192.168.1.5", ["192.168.1.5", d]], ["localhost", ["localhost", d]], ["[::1]:7801", ["::1", 7801]], ["::1", ["::1", d]], ["", []], ["not a real address", []], ["a.b:99999", []], ["a.b:0", []], ["a.b:x", []], ["7777", []], ["my address is a.ply.gg:5 ok?", ["a.ply.gg", 5]]]:
		if Net.address_of(x[0]) != x[1]: bad.append([x[0], Net.address_of(x[0])])
	ok("reads pasted addresses", bad.is_empty(), str(bad))
	ok("a missing number says so", not net.join("a.tun.ply.gg") and "number at the end" in net.note, net.note)
	for x in [["127.0.0.1:%d" % (d + 50), "no answer from the game"], ["no-such-name.invalid:5", "Could not find"], ["127.0.0.1:%d" % (d + 50), "no answer from the game"], ["[::1]:%d" % (d + 50), "no answer from the game"]]:
		main.menu.show_together(); net.join(x[0]); await bot.until(func(): return net.joining <= 0.0, 60.0); ok("failed try: " + x[0], x[1] in net.note, net.note)
	ok("the page offers the report", main.menu._buttons().any(func(b): return b.text == "Copy report")); print(FileAccess.get_file_as_string(NetReport.FILE))
	ok("can still host afterwards", net.host()); ok("the host page says nobody came", "Nobody" in net.report.knocks()[0]); await wait(2.5)
	if "--deaf" in OS.get_cmdline_user_args(): await wait(4.0); ok("a port that hears nothing is said plainly", net.deaf != "" and net.hosting, net.deaf)
	else: ok("the port hears itself", net.deaf == "" and "hears its own knock" in net.report.text()); ok("our own knock is not a visitor", "Nobody" in net.report.knocks()[0] and "outside: 0" in net.report.text())
	main.menu.show_together(); print(net.report.text()); net.leave()
	for way in ["*", "0.0.0.0"]:      # Windows may let two programs on one port: then either we do hear knocks, or the player is told after a moment
		var other := ENetMultiplayerPeer.new(); other.set_bind_ip(way); var got := other.create_server(Net.PORT, 2); var on := net.host(); var said := net.note; if on: await wait(7.0)
		var hears := on and net.deaf == "" and "hears its own knock" in net.report.text(); ok("a taken port is said plainly, or works anyway: " + way, got == OK and (not on and "already used" in said or on and (net.deaf != "" or hears)), "hosting %s, hears %s. %s%s" % [on, hears, said, net.deaf]); net.leave(); other.close(); await wait(0.5)
	get_tree().quit()
func duo() -> void:
	if bot.arg("tunnel") == "self": alone(); return
	var net: Net = main.net; var jobs: Jobs = main.jobs; var host_ := bot.arg("tunnel") == "host"; who = "Sam" if host_ else "Ben"; main.settings.name = who; main.new_game(); jobs.quiet = true
	if host_:
		print("Sam: loading, not hosting yet: wait for the next line"); await bot.until(func(): return jobs.known(), 60.0)
		main.save.money = 99999; main.save.owned = ["ridgeback", "homesteader"]; net.haul.buy_for_test(); net.haul.mine.follow(main.truck)
		main.menu._host(); await wait(1.0); var rng := RandomNumberGenerator.new(); rng.seed = 7
		for k in 200:
			if jobs.board.size() >= 20: break
			var j := jobs.fresh_one(rng, Vector3(rng.randf_range(-500, 500), 0, rng.randf_range(-500, 500)))
			if not j.is_empty(): jobs.add(j, false); j.eyes = ["abcdefgh1", "abcdefgh2", "abcdefgh3", "abcdefgh4", "abcdefgh5", "abcdefgh6"]; j.who = j.eyes.duplicate()
		var fill := jobs.board.filter(func(j): return j.type != "rescue" and not j.data.has("vic"))
		while fill.size() > 0 and jobs.board.size() < 20: var c: Dictionary = fill[jobs.board.size() % fill.size()].duplicate(true); c.id = jobs.board[-1].id + 1; jobs.board.append(c)
		var t := 0
		for k in 4: main.obstacles.log_across(t, 20 + k * 9, rng); t += 1
		var all := {}
		for k in 6: all[k * 99999999 + 1] = net.my_info()
		size_of("players list, 6 players", ["_players", all]); size_of("run", ["_run", net.run]); size_of("objective board, %d" % jobs.board.size(), ["_board", jobs.board]); size_of("logs, %d" % main.obstacles.logs.size(), ["_all", 1, main.obstacles._layout()]); size_of("rig with parked truck", ["_rig", net.haul._about()]); size_of("one objective", jobs.board[0])
		var f := PackedFloat32Array(); f.resize(35); size_of("own place (25 a second)", ["_state", 1, f, 1, 1]); f.resize(36); size_of("trailer and parked truck", ["_move", 1, f, 1]); f.resize(104); var i8 := PackedInt32Array(); i8.resize(8); size_of("8 rolling logs", ["_move", 1, i8, f]); f.resize(Victim.SIZE * 12); size_of("12 stranded trucks", ["_vics", 1, f])
		ok("hosting", net.hosting, net.note); print("Sam: READY"); ok("friend is here", await bot.until(func(): return net.ghosts.size() == 1, 120.0)); await wait(1.0)
		var want := sum(); print("Sam: SUM ", want); await bot.until(func(): return net.test_step >= 1, 60.0); ok("friend drove around with us", net.on and net.players.size() == 2 and net.ghosts.values()[0].visible)
		if net.get("report"): print(net.report.text())
		net._test_step.rpc(2); await wait(3.0); net.leave(); await wait(1.0); get_tree().quit(); return
	main.menu.show_together(); await wait(0.3); var t0 := Time.get_ticks_msec(); var seen := [""]
	net.join(bot.arg("tunnel")); var tell := func() -> void:
		if net.note != seen[0]: seen[0] = net.note; print("Ben: %5d ms  page says: %s" % [Time.get_ticks_msec() - t0, net.note])
	await bot.until(func(): tell.call(); return net.on or net.joining <= 0.0, 90.0); ok("gets in", net.on, "%d ms" % (Time.get_ticks_msec() - t0))
	ok("gets the objectives and logs", await bot.until(func(): tell.call(); return jobs.board.size() >= 20 and main.obstacles.logs.size() > 0 and net.haul.rigs.size() == 1, 45.0), "%d ms" % (Time.get_ticks_msec() - t0)); print("Ben: SUM ", sum())
	await wait(8.0); ok("still in", net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible, net.note)
	if net.get("report"): ok("report says in the game", net.report.stage() == "in"); print(net.report.text())
	if net.on: net._test_step.rpc(1); await bot.until(func(): return net.test_step >= 2, 20.0); ok("told when the host stops", await bot.until(func(): return not net.on, 15.0), net.note)
	if net.get("report"): print(net.report.text())
	get_tree().quit()
