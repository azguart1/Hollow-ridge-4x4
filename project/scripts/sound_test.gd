class_name SoundTest
extends Node
## Checks for the sounds. test_driver.gd starts it: -- --sound      It cannot listen, it can only measure.
var main
var bot: TestDriver

func ok(nm: String, good: bool, note := "") -> void: print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func secs(s: float) -> void:
	for k in int(s * 120.0): await get_tree().physics_frame

func run() -> void:
	main.menu._go(); bot.active = true; main.settings.fuel = false; await secs(1.0)
	files(); fades(); choices(); await trucks_(); await driving()
	print("SOUND TEST DONE"); get_tree().quit()

func files() -> void:
	var bad := []; var n := 0
	for id in SoundBank.sets.get("engines", {}):
		var k: String = id.get_slice("_", 0); var l: String = id.get_slice("_", 1); var turn := int(SoundBank.engine_info(k, l).unit)
		for i in 12:
			var s := SoundBank.engine_loop(k, l, "%s_%d" % ["off" if i < 6 else "on", i % 6 + 1]); n += 1
			if s == null or s.loop_mode != AudioStreamWAV.LOOP_FORWARD or s.loop_end % (turn * SoundBank.BANDS[i % 6]) != 0 or s.loop_end < 20000: bad.append("%s %d ends at %d" % [id, i, s.loop_end if s else -1])
	ok("engine loops load and hold whole turns", bad.is_empty() and n >= 60, "%d files %s" % [n, bad])
	bad = []; n = 0; var kept := SoundBank.choice
	for t in SoundBank.TOPICS:
		for l in SoundBank.letters(t):
			SoundBank.choice = kept.duplicate(); SoundBank.choice[t] = l
			for d in [TruckSounds.LOOPS, {"a": ["mud", "roll"], "b": ["wood", "scrape"], "c": ["body", "scrape"], "d": ["outside", "rain"]}]:
				for k in d:
					if d[k][0] != t: continue
					var s := SoundBank.loop(t, d[k][1]); n += 1
					if s == null or not s.loop or s.get_length() < 2.0: bad.append("%s %s %s" % [t, l, d[k][1]])
			for d in [TruckSounds.HITS, {"a": ["wood", "knock"], "b": ["wood", "creak"], "c": ["body", "thud"]}]:
				for k in d:
					if d[k][0] != t: continue
					var r := SoundBank.takes(t, d[k][1]); n += r.streams_count
					if r.streams_count < 2: bad.append("%s %s %s has %d takes" % [t, l, d[k][1], r.streams_count])
	SoundBank.choice = kept; ok("all other sounds load, loops loop, hits have takes", bad.is_empty() and n > 60, "%d files %s" % [n, bad])

## Turn the engine up slowly at every load and look at the loudness of the mix, using how alike the loops were measured to be.
func fades() -> void:
	for id in SoundBank.sets.get("engines", {}):
		var e := EngineSound.new(id.get_slice("_", 0), id.get_slice("_", 1)); var low := 9.0; var high := 0.0; var jump := 0.0; var most := 0; var sum := 0.0
		for q in 6:
			var was := PackedFloat32Array(); var rpm := 600.0
			while rpm < 5600.0:
				e.weigh(rpm, q / 5.0); var p := 0.0; var g := e.gains; var used := 0; var s := 0.0
				for i in 12: used += int(g[i] > 0.001); s += g[i]
				for load in 2:
					for i in 6: p += g[load * 6 + i] * g[load * 6 + i]
					for i in 5: p += 2.0 * g[load * 6 + i] * g[load * 6 + i + 1] * [e._off, e._on][load][i]
				for i in 6: p += 2.0 * g[i] * g[i + 6] * e._both[i]
				low = minf(low, p); high = maxf(high, p); most = maxi(most, used); sum = maxf(sum, s)
				if was.size() > 0:
					for i in 12: jump = maxf(jump, absf(g[i] - was[i]))
				was = g.duplicate(); rpm += 5.0
		# every loop peaks under -3 dB and the engine is never louder than +2 dB
		ok("fades %s" % id, low > 0.6 and high < 1.25 and jump < 0.05 and most <= 4 and sum * db_to_linear(2.0 - 3.0) < 2.0, "loudness %.1f to %.1f dB, biggest step %.3f, %d loops at once, gains add to %.2f" % [10.0 * log(low) / log(10.0), 10.0 * log(high) / log(10.0), jump, most, sum])
		var steps := e._unit * EngineSound.TURN / AudioServer.get_mix_rate() * 65536.0; e.rpm = 800.0
		var p := AudioStreamPlayer.new(); add_child(p); p.stream = e.stream; e.run(0.01, p, 800.0, 0.0, true); var hz := p.pitch_scale * EngineSound.TURN; var want := e.rpm / 120.0 * 420.0 / e._unit
		ok("pitch %s" % id, absf(hz / want - 1.0) < 0.002 and absf(p.pitch_scale * steps - roundf(p.pitch_scale * steps)) < 0.06, "%.2f turns of the cam a second, wanted %.2f" % [hz, want]); p.queue_free()

func choices() -> void:
	print("(the next lines complain on purpose)")
	var c := SoundBank.check({"engine_v8": "Z", "mud": 7, "water": null, "wood": "C", "trucks": {"xj": "rocket", "yj": "i4", "k": 3}})
	ok("bad choices fall back", c.engine_v8 == "A" and c.mud == "A" and c.water == "A" and c.wood == "C" and c.trucks == {"yj": "i4"}, str(c))
	c = SoundBank.check({}); ok("no choices at all still works", c.engine_i4 == "A" and c.tires == "A" and c.trucks.is_empty()); ok("trucks that is not a list", SoundBank.check({"trucks": 5}).trucks.is_empty())
	ok("unreadable file", SoundBank._json("res://data/nothing_here.json").is_empty())
	var file := SoundBank._json(SoundBank.FILE); var same := true
	for k in file: same = same and SoundBank.choice[k] == file[k]
	ok("data/sounds.json is all valid", file.size() >= 12 and same, str(file))
	ok("engine names", SoundBank.engine_named("diesel") == "diesel" and SoundBank.engine_named("../../x") == "v8" and SoundBank.engine_named(4) == "v8" and SoundBank.engine_named(null) == "v8")

func trucks_() -> void:
	var have := {}
	for id in Truck.TRUCKS: have[id] = Truck.TRUCKS[id].get("sound", "missing")
	ok("every truck names a real engine", have.values().all(func(k): return k in SoundBank.ENGINES), str(have))
	# a truck folder with a made-up engine still works, with a V8
	var dir := "user://soundtest"; DirAccess.make_dir_recursive_absolute(dir + "/x"); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://trucks/xj/truck.json")); d.id = "soundtest"; d.sound = "res://evil.gd"; d.model = "x.glb"
	var f := FileAccess.open(dir + "/x/x.glb", FileAccess.WRITE); f.store_string("x"); f.close(); f = FileAccess.open(dir + "/x/truck.json", FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	var found := {}; TruckLibrary.read_root(dir, found); ok("a truck with an unknown engine gets the V8", found.has("soundtest") and found.soundtest.sound == "v8")
	DirAccess.remove_absolute(dir + "/x/x.glb"); DirAccess.remove_absolute(dir + "/x/truck.json"); DirAccess.remove_absolute(dir + "/x"); DirAccess.remove_absolute(dir)
	for id in Truck.TRUCKS:
		main.save.truck = id; main.respawn_truck(true); await secs(0.4)
		ok("%s sounds like %s" % [id, SoundBank.engine_of(main.truck)], main.noise.engine.kind == SoundBank.engine_of(main.truck) and main.snd.engine.playing and main.snd.engine.stream == main.noise.engine.stream)

func driving() -> void:
	main.save.truck = "ridgeback"; main.respawn_truck(true); var t: Truck = main.truck; var e: EngineSound
	await secs(1.5); e = main.noise.engine; ok("idles", e.db > -14.0 and e.db < -7.0 and absf(e.rpm - t.rpm) < 60.0 and e.load_ < 0.05, "%.1f dB at %d rpm" % [e.db, e.rpm])
	t.throttle = 1.0; await secs(2.5); ok("foot down: louder, higher, on-throttle loops", e.load_ > 0.7 and e.db > -7.0 and e.rpm > 1500.0, "%.1f dB at %d rpm, load %.2f" % [e.db, e.rpm, e.load_]); ok("tires on the ground", main.noise._db.gravel > -50.0 or main.noise._db.dirt > -50.0)
	t.throttle = 0.0; t.brake = 1.0; await secs(0.6); t.brake = 0.0; ok("foot off", e.load_ < 0.3)
	t.flooded = true; await secs(1.5); ok("a stalled engine is silent", e.db < -70.0 and main.snd.engine.volume_db < -70.0, "%.0f dB" % e.db); t.flooded = false; t.flood_time = 0.0; await secs(1.0); ok("and comes back", e.db > -15.0)
	get_tree().paused = true
	for k in 240: await get_tree().process_frame
	var loud := []
	for k in TruckSounds.LOOPS: if main.snd[k].volume_db > -50.0: loud.append(k)
	ok("pause goes quiet", e.db < -60.0 and loud.is_empty(), "%.0f dB %s" % [e.db, loud]); get_tree().paused = false
	ok("the names other files use are there", ["engine", "gravel", "wind", "water", "winch", "crash", "chime", "fanfare", "click", "radio", "shutter"].all(func(k): return main.snd.has(k) and main.snd[k].stream != null))
	for k in TruckSounds.HITS: main.noise.hit(k, -30.0, 0.0)
	await secs(0.2); var t0 := Time.get_ticks_usec()
	for k in 1000: main.noise.step(0.008, true)
	ok("cheap enough", Time.get_ticks_usec() - t0 < 400000, "%.3f ms a frame" % ((Time.get_ticks_usec() - t0) / 1000000.0))
