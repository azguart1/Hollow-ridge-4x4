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
	files(); grounds(); fades(); choices(); buses(); await purity(); await trucks_(); await driving(); await full_mix()
	print("SOUND TEST DONE"); get_tree().quit()

func files() -> void:
	var bad := []; var n := 0
	for id in SoundBank.engines_here():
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
			for d in [TruckSounds.HITS, {"a": ["wood", "knock"], "b": ["wood", "creak"], "c": ["tires", "drop"]}]:
				for k in d:
					if d[k][0] != t: continue
					var r := SoundBank.takes(t, d[k][1]); n += r.streams_count
					if r.streams_count < 2: bad.append("%s %s %s has %d takes" % [t, l, d[k][1], r.streams_count])
	SoundBank.choice = kept; ok("all other sounds load, loops loop, hits have takes", bad.is_empty() and n > 60, "%d files %s" % [n, bad])

## Turn the engine up slowly at every load and look at the loudness of the mix, using how alike the loops were measured to be.
func fades() -> void:
	for id in SoundBank.engines_here():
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
		e.run(0.01, 800.0, 0.0, true); var hz := e.pitch * EngineSound.TURN; var want := e.rpm / 120.0 * 630.0 / e._unit
		ok("pitch %s" % id, absf(hz / want - 1.0) < 0.002 and absf(e.pitch * steps - roundf(e.pitch * steps)) < 0.06, "%.2f turns of the cam a second, wanted %.2f" % [hz, want])

func choices() -> void:
	print("(the next lines complain on purpose)")
	var c := SoundBank.check({"engine_v8": "Z", "mud": 7, "water": null, "wood": "C", "trucks": {"xj": "rocket", "yj": "i4", "k": 3}})
	ok("bad choices fall back", c.engine_v8 == SoundBank.letters("v8")[0] and c.mud == "A" and c.water == "A" and c.wood == ("C" if "C" in SoundBank.letters("wood") else "A") and c.trucks == {"yj": "i4"}, str(c))
	c = SoundBank.check({}); ok("no choices at all still works", c.engine_i4 == "A" and c.tires == "A" and c.trucks.is_empty()); ok("trucks that is not a list", SoundBank.check({"trucks": 5}).trucks.is_empty())
	ok("unreadable file", SoundBank._json("res://data/nothing_here.json").is_empty())
	var file := SoundBank._json(SoundBank.FILE); var same := true
	for k in file: same = same and SoundBank.choice[k] == file[k]
	ok("data/sounds.json is all valid", file.size() >= 12 and same, str(file))
	var x := ConfigFile.new(); var gone := []      # only where the source is: a finished game has no such file
	if x.load("res://export_presets.cfg") == OK:
		for k in SoundBank.choice: if SoundBank.choice[k] is String and str(x.get_value("preset.0", "exclude_filter", "")).split(",").has("sfx/%s/%s/*" % [k.replace("engine_", "engine/"), SoundBank.choice[k]]): gone.append(k)
	ok("the chosen sounds go into the finished game", gone.is_empty(), str(gone))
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
		ok("%s sounds like %s" % [id, SoundBank.engine_of(main.truck)], main.noise.engine.kind == SoundBank.engine_of(main.truck) and main.noise.engine.voices.size() == 12 and main.noise.engine.voices.all(func(p): return p.playing))

func driving() -> void:
	main.save.truck = "ridgeback"; main.respawn_truck(true); var t: Truck = main.truck; var e: EngineSound
	await secs(1.5); e = main.noise.engine; ok("idles", e.db > -14.0 and e.db < -7.0 and absf(e.rpm - t.rpm) < 60.0 and e.load_ < 0.05, "%.1f dB at %d rpm" % [e.db, e.rpm])
	t.throttle = 1.0; await secs(2.5); await bot.until(func(): return t.shift_wait <= 0.2, 3.0); await secs(0.3); ok("foot down: louder, higher, on-throttle loops", e.load_ > 0.7 and e.db > -7.0 and e.rpm > 1500.0, "%.1f dB at %d rpm, load %.2f" % [e.db, e.rpm, e.load_]); ok("tires on the ground", TruckSounds.GROUNDS.any(func(g): return main.noise._db[g + "_roll"] > -50.0))
	t.throttle = 0.0; t.brake = 1.0; await secs(0.6); t.brake = 0.0; ok("foot off", e.load_ < 0.3)
	t.flooded = true; await secs(1.5); ok("a stalled engine is silent", e.db < -70.0 and main.snd.engine.volume_db < -70.0, "%.0f dB" % e.db); t.flooded = false; t.flood_time = 0.0; await secs(1.0); ok("and comes back", e.db > -15.0)
	get_tree().paused = true
	for k in 240: await get_tree().process_frame
	var loud := []
	for k in TruckSounds.LOOPS: if main.snd[k].volume_db > -50.0: loud.append(k)
	ok("pause goes quiet", e.db < -60.0 and loud.is_empty(), "%.0f dB %s" % [e.db, loud]); get_tree().paused = false
	ok("the names other files use are there", ["engine", "gravel_roll", "wind", "water", "winch", "crash", "chime", "fanfare", "click", "radio", "shutter"].all(func(k): return main.snd.has(k) and main.snd[k].stream != null))
	for k in TruckSounds.HITS: main.noise.hit(k, -30.0, 0.0)
	await secs(0.2); var t0 := Time.get_ticks_usec()
	var spent := 0
	for k in 60: t0 = Time.get_ticks_usec(); main.noise.step(0.008, true); spent += Time.get_ticks_usec() - t0; await get_tree().process_frame
	ok("cheap enough", spent < 60 * 500, "%.3f ms a frame" % (spent / 60000.0))

# ---------- what is in the files
## Plays a stream here and now, without a speaker: mono samples at the mixer's rate.
func hear(s: AudioStream, secs_: float) -> PackedFloat32Array:
	var p := s.instantiate_playback(); p.start(); var b := p.mix_audio(1.0, int(secs_ * AudioServer.get_mix_rate())); var o := PackedFloat32Array(); o.resize(b.size())
	for k in b.size(): o[k] = b[k].x
	return o
const FFT := 4096
## Average power in each step of the spectrum, out of a few windows.
func spectrum(x: PackedFloat32Array, windows := 10) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(FFT / 2); var turn := PackedFloat32Array(); turn.resize(FFT * 2)
	for k in FFT: turn[k * 2] = cos(TAU * k / FFT); turn[k * 2 + 1] = -sin(TAU * k / FFT)
	var bits := 12; var rev := PackedInt32Array(); rev.resize(FFT)
	for k in FFT: rev[k] = (rev[k >> 1] >> 1) | ((k & 1) << (bits - 1))
	for w in windows:
		var from := (x.size() - FFT) * w / maxi(windows - 1, 1); var re := PackedFloat32Array(); var im := PackedFloat32Array(); re.resize(FFT); im.resize(FFT)
		for k in FFT: re[rev[k]] = x[from + k] * (0.5 - 0.5 * cos(TAU * k / FFT))
		var half := 1
		while half < FFT:
			var jump := FFT / (half * 2)
			for a in half:
				var c := turn[a * jump * 2]; var d := turn[a * jump * 2 + 1]
				for i in range(a, FFT, half * 2): var j := i + half; var r := re[j] * c - im[j] * d; var q := re[j] * d + im[j] * c; re[j] = re[i] - r; im[j] = im[i] - q; re[i] += r; im[i] += q
			half *= 2
		for k in FFT / 2: out[k] += re[k] * re[k] + im[k] * im[k]
	return out
func band(p: PackedFloat32Array, lo: float, hi: float) -> float:      # share of the whole, dB
	var step := AudioServer.get_mix_rate() / FFT; var all := 0.0; var s := 0.0
	for k in range(2, p.size()): all += p[k]; s += p[k] if k * step >= lo and k * step < hi else 0.0
	return 10.0 * log(s / all + 1e-12) / log(10.0)
func note_in(p: PackedFloat32Array) -> float:      # how far the strongest single tone stands out of its surroundings, dB
	var step := AudioServer.get_mix_rate() / FFT; var worst := 0.0; var top := 0.0
	for k in range(6, 700): top = maxf(top, p[k])
	for k in range(12, 700):
		if p[k] < top * 0.001: continue
		var near := []
		for j in range(-9, 10): if absi(j) > 2: near.append(p[k + j])
		near.sort(); worst = maxf(worst, 10.0 * log(p[k] / near[near.size() / 2]) / log(10.0))
	return worst
func grounds() -> void:
	var says := []; var good := true
	for g in TruckSounds.GROUNDS:
		for w in ["_slow", "_roll", "_slip"]:
			if not TruckSounds.LOOPS.has(g + w): continue
			var p := spectrum(hear(SoundBank.loop("tires", g + w), 5.5), 24); var low := band(p, 40, 250); var high := band(p, 2000, 16000); var note := note_in(p)
			good = good and low > (-7.0 if g != "rock" else -9.0) and note < 7.5 and (high > -30.0 if g != "rubber" else band(p, 0, 420) > -0.6); says.append("%s%s low %.0f high %.0f note %.1f" % [g, w, low, high, note])
	ok("every tire loop has a low end, highs where they belong, and no note in it", good, ", ".join(says))
	says = []; good = true
	for k in [["tires", "drop"], ["tires", "bounce"], ["tires", "rub"], ["wood", "creak"]]:
		var i := 1; var most := 0.0; var up := -99.0
		while ResourceLoader.exists(SoundBank.path(k[0], "%s_%d" % [k[1], i])):
			var s: AudioStream = load(SoundBank.path(k[0], "%s_%d" % [k[1], i])); var x := hear(s, s.get_length()); x.resize(maxi(x.size(), FFT * 2)); var p := spectrum(x, 3); most = maxf(most, note_in(p)); up = maxf(up, band(p, 1000, 16000)); i += 1
		good = good and most < 14.0 and up < (-9.0 if k[0] == "wood" else -18.0) and i > 3; says.append("%s note %.1f, above 1000 Hz %.0f dB" % [k[1], most, up])
	ok("rubber, drops and creaks are dull and do not squeak", good, ", ".join(says)); ok("no squeak files are left", not ResourceLoader.exists("res://sfx/tires/A/squeak_1.ogg"))
	says = []; good = true
	for id in SoundBank.engines_here():
		for n in ["off_1", "on_4"]:
			var s := SoundBank.engine_loop(id.get_slice("_", 0), id.get_slice("_", 1), n); var rate := s.mix_rate; s.mix_rate = 47250; var x := hear(s, 1.7); s.mix_rate = rate; var p := spectrum(x); var a := band(p, 24, 160); var b := band(p, 2000, 16000)
			good = good and a > -11.0 and b > -24.0; says.append("%s %s %.0f/%.0f" % [id, n, a, b])
	ok("engines have a low end and highs", good, "dB under 160 Hz / over 2000 Hz: " + ", ".join(says))

func buses() -> void:
	var all := ["Engine", "Tires", "Mud and water", "Logs and hits", "Winch and trailer", "Outside", "Menu"]; var good := true
	for n in all: var b := SoundBank.bus(n); var i := AudioServer.get_bus_index(b); good = good and i > 0 and AudioServer.get_bus_send(i) == &"Master" and SoundBank.bus(n) == b and AudioServer.get_bus_index(b) == i
	var odd := []
	for k in main.snd: if not k in ["chime", "fanfare", "click", "radio", "shutter"] and not str(main.snd[k].bus) in all: odd.append(k)
	ok("every sound has a volume group", good and odd.is_empty() and str(main.snd.engine.bus) == "Engine", str(odd))

# ---------- what comes out
var _tick := 0
func beat() -> void:      # one frame in real time, whatever --fixed-fps says: the mixer runs on the clock
	await get_tree().process_frame
	var left := _tick + 16667 - Time.get_ticks_usec()
	if left > 0: OS.delay_usec(left)
	_tick = maxi(_tick + 16667, Time.get_ticks_usec() - 30000)
func ear(bus: int, at := -1) -> AudioEffectCapture: var c := AudioEffectCapture.new(); c.buffer_length = 3.0; AudioServer.add_bus_effect(bus, c, at); return c
func drain(c: AudioEffectCapture, into: PackedFloat32Array) -> void:
	for v in c.get_buffer(c.get_frames_available()): into.append(v.x)
## Clicks: a jump of one or two samples that stands far above everything around it.
func clicks(x: PackedFloat32Array, least := 0.01) -> Array:
	var n := 0; var worst := 0.0; var where := []; var B := 256; var was := 0.0; var k := 2
	var tops := PackedFloat32Array(); var rms := PackedFloat32Array()
	while k + B < x.size():
		var top := 0.0; var s := 0.0
		for i in range(k, k + B): var d := absf(x[i] - 2.0 * x[i - 1] + x[i - 2]); top = maxf(top, d); s += d * d
		tops.append(top); rms.append(sqrt(s / B)); k += B
	for i in range(1, tops.size() - 1):
		var near := maxf(maxf(rms[i - 1], rms[i + 1]), 0.0002); was = tops[i] / near
		if tops[i] > least: worst = maxf(worst, was)
		if tops[i] > least and was > 25.0: n += 1; where.append(snappedf((i * B) / 44100.0, 0.01))
	return [n, worst, where]

## The engine code with plain tones in place of the recordings: whatever else comes out is made by the code. In 0.15 this crackled.
func purity() -> void:
	var kept := SoundBank._loops.duplicate(); var turn := int(SoundBank.engine_info("v8").unit)
	for i in 12:
		var nm := "%s_%d" % ["off" if i < 6 else "on", i % 6 + 1]; var s: AudioStreamWAV = SoundBank.engine_loop("v8", SoundBank.choice.engine_v8, nm).duplicate(); var one: int = turn * SoundBank.BANDS[i % 6]; var d := PackedByteArray(); d.resize((one * 8 + 1) * 2)
		for k in one * 8 + 1: d.encode_s16(k * 2, roundi(16000.0 * sin(TAU * 4.0 * k / one)))
		s.format = AudioStreamWAV.FORMAT_16_BITS; s.data = d; s.loop_end = one * 8; SoundBank._loops["res://sfx/engine/v8/%s/%s.wav" % [SoundBank.choice.engine_v8, nm]] = s
	var e := EngineSound.new("v8").start(self, false); var c := ear(AudioServer.get_bus_index(e.voices[0].bus)); var x := PackedFloat32Array(); _tick = Time.get_ticks_usec(); var way := [[800, 0], [3300, 1], [900, 0], [1500, 1], [4500, 1], [3000, 0], [4300, 1], [800, 0]]
	for k in 420: var q: Array = way[k / 60 % way.size()]; e.run(1.0 / 60.0, lerpf(e.rpm, q[0], 0.1), q[1], true, 6.0); await beat(); drain(c, x)
	SoundBank._loops = kept; e.hub.queue_free(); AudioServer.remove_bus_effect(AudioServer.get_bus_index(e.voices[0].bus), 1)
	var top := 0.0; var jump := 0.0
	for k in range(2, x.size()): top = maxf(top, absf(x[k])); jump = maxf(jump, absf(x[k] - 2.0 * x[k - 1] + x[k - 2]))
	ok("a pure tone stays pure while the pedal and the revs change", x.size() > 200000 and top > 0.1 and top < 2.0 and jump / top < 0.006, "sharpest corner %.4f of the peak, %.1f s heard" % [jump / maxf(top, 0.001), x.size() / 44100.0])

## A drive over all kinds of ground, listened to in front of the limiter and behind it. Then the worst moment there can be.
func full_mix() -> void:
	main.save.truck = "k10" if Truck.TRUCKS.has("k10") else "ridgeback"; main.save.up = {main.save.truck: {"lift": 2, "tires": 2, "lockers": 1, "engine": 1}}; main.respawn_truck(true); var t: Truck = main.truck; t.mode = 2; t.locked = true
	var raw := ear(0, 0); var end := ear(0); var a := PackedFloat32Array(); var b := PackedFloat32Array(); var heard := {}; _tick = Time.get_ticks_usec()
	for leg in [["trail", 9.0, 9.0], ["tires", 2.0, 7.0], ["rocks", 1.6, 7.0], ["bog", 9.0, 6.0], ["pull", 30.0, 7.0]]:
		var path := []
		match leg[0]:
			"tires": var q: Array = main.obstacles.data.tires[0]; var on := []; for z in range(-6, 14, 2): on.append(Vector3(q[1], 0, q[3] + z)); path = on
			"rocks": var g: Dictionary = main.obstacles.data.gardens.filter(func(z): return z.stars >= 3)[0]; for k in 14: path.append(main.pt(g.trail, int(g.start / 2.0) - 1 + k))
			"bog": for q in WetTest.SOUP: path.append(Vector3(q[0], 0, q[1]))
			_: for k in 60: path.append(main.pt(1, (6 if leg[0] == "trail" else 70) + k))
		var p: Vector3 = path[0]; var to: Vector3 = path[1]; t.place(Vector3(p.x, main.world.height(p.x, p.z) + main.world.mud.thick(p.x, p.z) + 0.9, p.z), atan2(p.x - to.x, p.z - to.z)); var i := 1; var time := 0.0; t.mode = 1 if leg[0] == "bog" else 2; t.locked = leg[0] != "bog"
		while time < leg[2]:
			await beat(); time += 1.0 / 60.0; drain(raw, a); drain(end, b); var here := t.global_position
			while i < path.size() - 1 and Vector2(path[i].x - here.x, path[i].z - here.z).length() < 4.0: i += 1
			var loc: Vector3 = t.global_transform.affine_inverse() * Vector3(path[i].x, here.y, path[i].z); t.steer_in = clampf(atan2(-loc.x, -loc.z) * 2.2, -1, 1); t.throttle = 1.0 if leg[0] == "bog" else clampf((leg[1] - t.speed()) * 0.6 + 0.15, 0, 1)
			for k in TruckSounds.LOOPS: heard[k] = maxf(heard.get(k, -60.0), main.noise._db[k])
	var f := bot.arg("wav")
	if f != "": FileAccess.open(f, FileAccess.WRITE).store_buffer(a.to_byte_array())
	var top := 0.0
	for v in a: top = maxf(top, absf(v))
	var c := clicks(a); var says := []
	for k in heard: if heard[k] > -45.0: says.append("%s %.0f" % [k, heard[k]])
	ok("a whole drive does not clip", a.size() > 1000000 and top < 1.0, "loudest %.1f dB before the limiter, %.0f s" % [linear_to_db(top), a.size() / 44100.0]); ok("and has no clicks", c[0] == 0 and raw.get_discarded_frames() == 0, "%d, sharpest %.1f times its surroundings %s" % c)
	ok("rock, dirt, gravel, grass, rubber and mud were all heard", ["rock", "dirt", "gravel", "grass", "rubber"].all(func(g): return heard[g + "_roll"] > -45.0 or heard[g + "_slip"] > -45.0) and heard.mud > -45.0, ", ".join(says))
	# six trucks flat out beside us, everything hits at once
	a.clear(); b.clear(); drain(raw, a); drain(end, b); a.clear(); b.clear(); var pack := []
	for k in 5: pack.append(EngineSound.new(SoundBank.ENGINES[k]).start(self, false))
	for k in 180:
		for e in pack: e.run(1.0 / 60.0, 4400.0, 1.0, true, 6.0)
		if k % 20 == 10:
			for h in TruckSounds.HITS: main.noise.hit(h, -2.0, 0.0)
		await beat(); drain(raw, a); drain(end, b)
	for e in pack: e.hub.queue_free()
	top = 0.0; var out := 0.0
	for v in a: top = maxf(top, absf(v))
	for v in b: out = maxf(out, absf(v))
	ok("the worst moment is held down by the limiter", out <= db_to_linear(-0.8) and out > 0.3, "%.1f dB goes in, %.1f dB comes out" % [linear_to_db(top), linear_to_db(out)])
	for k in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1): if AudioServer.get_bus_effect(0, k) is AudioEffectCapture: AudioServer.remove_bus_effect(0, k)
